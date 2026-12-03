// The box a shot's field draws in the Script's heads and the Shots tab: a rounded box with the text inset in it, drawn
// solid with an accent border while the field is typed in and faint while the pointer is over a field that takes
// typing, and never the system's focus ring. The inset is always part of the field's size, so the text stands in the
// same place whether or not it is being typed in, and the fitting of a head and a row counts it here.

import CoreGraphics

public enum FieldBox {
    /// The room between the text and the box's left and right sides.
    public static let horizontal: CGFloat = 6
    /// The room between the text and the box's top and bottom.
    public static let vertical: CGFloat = 3
    /// The box's corner radius.
    public static let radius: CGFloat = 4
    /// The width the box adds to its text.
    public static var width: CGFloat { 2 * horizontal }
    /// The height the box adds to its text.
    public static var height: CGFloat { 2 * vertical }
}
