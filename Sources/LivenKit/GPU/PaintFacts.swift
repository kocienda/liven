import LivenEngine

extension PaintStore {
    /// What a scene's plans read of every shape, worked out once: none of it changes after the movie is read. The
    /// scene's store keeps it (`Scene.paintFacts`) and reads none of it.
    struct Facts {
        /// Hidden, itself or by a group above it.
        var hidden: [Bool]
        /// Nothing but the shape itself is planned at its place: no echo, no light edge, no cell's light.
        var plain: [Bool]
        /// The moment past which the shape's item may be kept (`FramePlan.Keep.from`); `+∞` for never.
        var from: [Double]
        /// The outermost group the shape is in, -1 for a shape in none; and each such group once.
        var top: [Int]
        var tops: [Int]
        /// The shapes and the groups the file writes at each address: every copy of one written once.
        var shapesAt: [SceneFile.Address: [Int]] = [:]
        var groupsAt: [SceneFile.Address: [Int]] = [:]
        /// The group each shape and each group is in, -1 for none.
        var shapeParent: [Int] = []
        var groupParent: [Int] = []
    }
}
