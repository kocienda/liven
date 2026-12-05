/// Where the layers of one picture are flattened before they are set down: pages `side` a side, each filled
/// along shelves as tall as their tallest layer, and a page of its own for a layer larger than a page. It holds
/// no Metal: the GPU painter makes a texture for each page, as large as what the page came to hold.
struct LayerAtlas {
    /// Where a layer stands: its page and its corner there.
    struct Place: Equatable {
        var page: Int
        var x: Int, y: Int
    }

    struct Page: Equatable {
        /// How much of the page is used, from its corner.
        var width = 0, height = 0
        /// Where the next layer goes, and how tall the shelf it goes on has come to be.
        var x = 0, y = 0, shelf = 0
        /// One layer larger than a page, alone.
        var own = false
    }

    /// Kept clear between two layers, so a read between texels at one's edge finds nothing of the other.
    static let gutter = 1

    let side: Int
    private(set) var pages: [Page] = []
    /// The page still being filled.
    private var open: Int?

    init(side: Int) {
        self.side = max(side, 1)
    }

    /// A place for a layer `w` by `h`.
    mutating func place(width w: Int, height h: Int) -> Place {
        if w > side || h > side {
            pages.append(Page(width: w, height: h, own: true))
            return Place(page: pages.count - 1, x: 0, y: 0)
        }
        if let p = open {
            var page = pages[p]
            if page.x + w > side {
                page.y += page.shelf + Self.gutter
                page.x = 0
                page.shelf = 0
            }
            if page.y + h <= side {
                let place = Place(page: p, x: page.x, y: page.y)
                page.x += w + Self.gutter
                page.shelf = max(page.shelf, h)
                page.width = max(page.width, place.x + w)
                page.height = max(page.height, place.y + h)
                pages[p] = page
                return place
            }
        }
        pages.append(Page())
        open = pages.count - 1
        return place(width: w, height: h)
    }
}
