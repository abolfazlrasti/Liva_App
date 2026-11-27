/// Space the floating bottom bar takes (bar 52 + margin 8 + breathing room).
/// Scrollable pages add this (plus the system inset) at the end of lists.
const double kNavBarSpace = 52 + 8 + 24;

/// Gap between the bottom edge of a blurred page header and the first
/// content row. The header fades out over ~24px below its edge, so content
/// must start below that (otherwise the first boxes look smudged).
const double kHeaderGap = 32;
