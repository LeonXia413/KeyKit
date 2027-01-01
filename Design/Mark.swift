import CoreGraphics

enum KitMark {
    // Single outline for the template icon and the signed-distance glass renderer.
    static let path: CGPath = {
        let shape = CGMutablePath()
        let vertices: [(CGFloat,CGFloat)] = [
            (190,222), (246,166), (386,166), (386,440),
            (635,166), (868,166), (559,502), (873,852),
            (633,852), (386,571), (386,796), (330,852), (190,852)
        ]
        shape.addLines(between: vertices.map { CGPoint(x:$0.0,y:$0.1) })
        shape.closeSubpath()
        return shape
    }()
}
