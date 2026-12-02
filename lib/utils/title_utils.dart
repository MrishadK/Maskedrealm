// lib/utils/title_utils.dart
class TitleUtils {
  static String normalize(String title) {
    String root = title.toLowerCase();

    // 1. Remove Season/Part/Cour info (e.g., "Attack on Titan Season 2")
    root = root.replaceAll(
      RegExp(r'\s+(:?season|part|cour)\s+\d+.*$', caseSensitive: false),
      '',
    );

    // 2. Remove ordinal seasons (e.g., "2nd Season")
    root = root.replaceAll(
      RegExp(r'\s+\d+(?:st|nd|rd|th)\s+season.*$', caseSensitive: false),
      '',
    );

    // 3. Remove specific suffixes (e.g., ": The Final Season")
    root = root.replaceAll(
      RegExp(r':\s+the\s+final\s+season.*$', caseSensitive: false),
      '',
    );

    // 4. Remove colon subtitles often used for movies or sequels if they make the title too specific
    // (Optional: be careful not to strip essential subtitles)

    // Capitalize first letter of words for display
    return root
        .trim()
        .split(' ')
        .map((str) {
          if (str.isEmpty) return '';
          return str[0].toUpperCase() + str.substring(1);
        })
        .join(' ');
  }
}
