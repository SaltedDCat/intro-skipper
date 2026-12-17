// SPDX-FileCopyrightText: 2026 rlauuzo
// SPDX-License-Identifier: GPL-3.0-only

using System.IO.Enumeration;
using IntroSkipper.Configuration;
using IntroSkipper.Data;

namespace IntroSkipper.Helper;

internal sealed class ExclusionPolicy
{
    private readonly HashSet<string> _seriesNames;
    private readonly HashSet<string> _movieNames;
    private readonly IReadOnlyList<string> _pathRoots;
    private readonly HashSet<string> _fileNamePatterns;

    private ExclusionPolicy(
        HashSet<string> seriesNames,
        HashSet<string> movieNames,
        IReadOnlyList<string> pathRoots,
        HashSet<string> fileNamePatterns)
    {
        _seriesNames = seriesNames;
        _movieNames = movieNames;
        _pathRoots = pathRoots;
        _fileNamePatterns = fileNamePatterns;
        BroadPathRootCount = pathRoots.Count(IsBroadPathRoot);
    }

    // Filesystem roots, drive roots and bare UNC shares among the path exclusions; each
    // excludes an entire volume, which is worth one warning per inventory.
    public int BroadPathRootCount { get; }

    public static ExclusionPolicy FromConfiguration(PluginConfiguration config)
    {
        return new ExclusionPolicy(
            CreateNameSet(config.SeriesExclusions),
            CreateNameSet(config.MovieExclusions),
            CreatePathRoots(config.PathExclusions),
            CreateNameSet(config.FileNameExclusions));
    }

    public ExclusionDecision EvaluateSeries(string? seriesName, string? path)
    {
        var pathDecision = EvaluatePath(path);
        if (pathDecision.IsExcluded)
        {
            return pathDecision;
        }

        var name = seriesName?.Trim() ?? string.Empty;
        if (name.Length == 0)
        {
            return ExclusionDecision.Included;
        }

        return _seriesNames.Contains(name)
            ? new ExclusionDecision(true, name)
            : ExclusionDecision.Included;
    }

    public ExclusionDecision EvaluateMovie(string? movieName, string? path)
    {
        var pathDecision = EvaluatePath(path);
        if (pathDecision.IsExcluded)
        {
            return pathDecision;
        }

        var name = movieName?.Trim() ?? string.Empty;
        return name.Length > 0 && _movieNames.Contains(name)
            ? new ExclusionDecision(true, name)
            : ExclusionDecision.Included;
    }

    private ExclusionDecision EvaluatePath(string? path)
    {
        var normalizedPath = NormalizePath(path);
        if (normalizedPath.Length == 0)
        {
            return ExclusionDecision.Included;
        }

        foreach (var root in _pathRoots)
        {
            if (IsPathMatch(normalizedPath, root))
            {
                return new ExclusionDecision(true, "PathExclusions");
            }
        }

        var fileName = normalizedPath.AsSpan(normalizedPath.LastIndexOf('/') + 1);
        foreach (var pattern in _fileNamePatterns)
        {
            if (FileSystemName.MatchesSimpleExpression(pattern, fileName, ignoreCase: true))
            {
                return new ExclusionDecision(true, "FileNameExclusions");
            }
        }

        return ExclusionDecision.Included;
    }

    private static HashSet<string> CreateNameSet(IEnumerable<string?> entries)
    {
        var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var entry in entries)
        {
            if (entry?.Trim() is { Length: > 0 } trimmed)
            {
                names.Add(trimmed);
            }
        }

        return names;
    }

    private static IReadOnlyList<string> CreatePathRoots(IEnumerable<string?> entries)
    {
        var roots = new List<string>();
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        foreach (var entry in entries)
        {
            var normalized = NormalizePath(entry);
            if (normalized.Length > 0 && seen.Add(normalized))
            {
                roots.Add(normalized);
            }
        }

        return roots;
    }

    private static bool IsPathMatch(string normalizedPath, string root)
    {
        if (string.Equals(normalizedPath, root, StringComparison.OrdinalIgnoreCase))
        {
            return true;
        }

        if (root == "/")
        {
            return normalizedPath.StartsWith('/');
        }

        return normalizedPath.StartsWith(root + "/", StringComparison.OrdinalIgnoreCase);
    }

    private static string NormalizePath(string? path)
    {
        if (string.IsNullOrWhiteSpace(path))
        {
            return string.Empty;
        }

        var normalized = path.Trim().Replace('\\', '/');
        while (normalized.Length > 1 &&
               normalized.EndsWith('/') &&
               !IsDriveRootWithSeparator(normalized))
        {
            normalized = normalized[..^1];
        }

        return IsDriveRootWithSeparator(normalized) ? normalized[..2] : normalized;
    }

    private static bool IsDriveRootWithSeparator(string path)
        => path.Length == 3 &&
           char.IsAsciiLetter(path[0]) &&
           path[1] == ':' &&
           path[2] == '/';

    private static bool IsBroadPathRoot(string path)
    {
        if (path == "/" || IsDriveRoot(path))
        {
            return true;
        }

        return path.StartsWith("//", StringComparison.Ordinal) &&
               path.Split('/', StringSplitOptions.RemoveEmptyEntries).Length == 2;
    }

    private static bool IsDriveRoot(string path)
        => path.Length == 2 &&
           char.IsAsciiLetter(path[0]) &&
           path[1] == ':';
}
