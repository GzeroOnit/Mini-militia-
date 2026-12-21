import UIKit
import SwiftUI
import RigCore

struct Stage: UIViewRepresentable {
    @ObservedObject var s: Studio
    var pencil: Bool
    func makeUIView(context:Context) -> Board { Board(s) }
    func updateUIView(_ view:Board,context:Context) {
        view.edit.allowedTouchTypes = pencil ? [NSNumber(value:UITouch.TouchType.pencil.rawValue)] : [0,1,2,3]
        view.refresh()
    }
}

final class Board: UIView, UIGestureRecognizerDelegate {
    let s: Studio
    let surface = RigSurface()
    let lines = CAShapeLayer(), dots = CAShapeLayer()
    var zoom = 1.0, angle = 0.0, pan = CGPoint.zero
    var matrix = CGAffineTransform.identity
    var lastFit = -1
    var vertex: Int?
    var last = CGPoint.zero
    let edit = Stroke()
    var frameLayers = [Layer]()
    var controls = [CGPoint]()
    init(_ studio: Studio) {
        s = studio
        super.init(frame:.zero)
        clipsToBounds = true
        addSubview(surface)
        for shape in [lines,dots] {
            shape.strokeColor = UIColor.systemMint.cgColor
            shape.fillColor = shape === dots ? UIColor.black.cgColor : nil
            shape.lineWidth = shape === dots ? 1.5 : 0.75
            layer.addSublayer(shape)
        }
        let nav = UIPanGestureRecognizer(target:self,action:#selector(navigate))
        nav.minimumNumberOfTouches = 2
        let pinch = UIPinchGestureRecognizer(target:self,action:#selector(magnify))
        let spin = UIRotationGestureRecognizer(target:self,action:#selector(rotateView))
        for gesture in [nav as UIGestureRecognizer,pinch,spin] {
            gesture.delegate = self; addGestureRecognizer(gesture)
        }
        edit.maximumNumberOfTouches = 1
        edit.addTarget(self,action:#selector(drag))
        addGestureRecognizer(edit)
        addInteraction(UIContextMenuInteraction(delegate:self))
        for n in 1...3 {
            let tap = UITapGestureRecognizer(target:self,action:#selector(tapped))
            tap.numberOfTouchesRequired = n; addGestureRecognizer(tap)
        }
    }
    required init?(coder:NSCoder) { fatalError() }
    func gestureRecognizer(_ gestureRecognizer:UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other:UIGestureRecognizer) -> Bool {
        other !== edit && !(other is UITapGestureRecognizer)
    }
    override func layoutSubviews() { super.layoutSubviews(); surface.frame = bounds; refresh() }
    @objc func navigate(_ g:UIPanGestureRecognizer) {
        let d = g.translation(in:self); pan.x += d.x; pan.y += d.y
        g.setTranslation(.zero,in:self); refresh()
    }
    @objc func magnify(_ g:UIPinchGestureRecognizer) {
        zoom = min(20,max(0.1,zoom*g.scale)); g.scale = 1; s.zoom = zoom; refresh()
    }
    @objc func rotateView(_ g:UIRotationGestureRecognizer) { angle += g.rotation; g.rotation = 0; refresh() }
    override func draw(_ rect:CGRect) {
        guard let c = UIGraphicsGetCurrentContext() else { return }
        c.setFillColor(UIColor(white:0.075,alpha:1).cgColor); c.fill(bounds)
        c.concatenate(matrix)
        c.clip(to:CGRect(x:0,y:0,width:s.rig.width,height:s.rig.height))
        c.setFillColor(UIColor(white:0.24,alpha:1).cgColor); c.fill(c.boundingBoxOfClipPath)
        c.setFillColor(UIColor(white:0.28,alpha:1).cgColor)
        let k = max(1,Int(14/hypot(matrix.a,matrix.b)))
        for y in stride(from:0,to:s.rig.height,by:k) {
            for x in stride(from:(y/k%2)*k,to:s.rig.width,by:k*2) { c.fill(CGRect(x:x,y:y,width:k,height:k)) }
        }
    }
    func refresh() {
        guard bounds.width > 0, bounds.height > 0 else { return }
        if lastFit != s.fit { zoom = 1; angle = 0; pan = .zero; lastFit = s.fit }
        let w = Double(s.rig.width), h = Double(s.rig.height)
        let k = min(bounds.width/w,bounds.height/h)*zoom*0.91
        matrix = CGAffineTransform(translationX:bounds.midX+pan.x,y:bounds.midY+pan.y).rotated(by:angle).scaledBy(x:k,y:k).translatedBy(x:-w/2,y:-h/2)
        setNeedsDisplay()
        frameLayers = s.frame
        surface.display(layers:frameLayers,size:CGSize(width:w,height:h),transform:matrix)
        let path = UIBezierPath(), points = UIBezierPath()
        controls = []
        func screen(_ p:Point)->CGPoint { CGPoint(x:p.x,y:p.y).applying(matrix) }
        if s.workspace == .model, let id = s.selection {
            if let i = s.layer {
                let mesh = frameLayers[i].mesh
                controls = mesh.vertices.map(screen)
                for j in stride(from:0,to:mesh.indices.count,by:3) {
                    path.move(to:controls[mesh.indices[j]])
                    path.addLine(to:controls[mesh.indices[j+1]])
                    path.addLine(to:controls[mesh.indices[j+2]])
                    path.close()
                }
            } else if let i = s.deformer {
                controls = s.rig.controls(id).map(screen)
                let n = s.rig.deformers[i].divisions + 1
                for j in controls.indices {
                    if j >= n { path.move(to:controls[j-n]); path.addLine(to:controls[j]) }
                    if j % n > 0 { path.move(to:controls[j-1]); path.addLine(to:controls[j]) }
                }
            }
            if s.mode == .mesh || s.deformer != nil {
                for p in controls { points.append(UIBezierPath(ovalIn:CGRect(x:p.x-3,y:p.y-3,width:6,height:6))) }
            }
        }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        lines.path = path.cgPath; dots.path = points.cgPath; CATransaction.commit()
    }
    @objc func tapped(_ g:UITapGestureRecognizer) {
        if g.numberOfTouchesRequired == 2 { s.undo(); return }
        if g.numberOfTouchesRequired == 3 { s.redo(); return }
        guard s.workspace == .model else { return }
        let p = g.location(in:self).applying(matrix.inverted())
        if s.mode == .add, let i = s.layer, !s.rig.layers[i].locked {
            guard !s.rig.poses.contains(where:{$0.object == s.selection}), s.rig.layers[i].parent == nil else {
                s.message = "Insert vertices before parenting or binding the mesh."; return
            }
            s.checkpoint()
            _ = s.rig.layers[i].mesh.insert(at:Point(x:p.x,y:p.y)); return
        }
        for l in frameLayers.reversed() where l.visible && !l.locked {
            let m = l.mesh
            for j in stride(from:0,to:m.indices.count,by:3) {
                let a = m.vertices[m.indices[j]], b = m.vertices[m.indices[j+1]], c = m.vertices[m.indices[j+2]]
                func cross(_ a:Point,_ b:Point)->Double { (b.x-a.x)*(p.y-a.y)-(b.y-a.y)*(p.x-a.x) }
                let d = [cross(a,b),cross(b,c),cross(c,a)]
                if d.allSatisfy({$0 >= 0}) || d.allSatisfy({$0 <= 0}) { s.selection = l.id; return }
            }
        }
    }
    @objc func drag(_ g:UIPanGestureRecognizer) {
        guard s.workspace == .model, let id = s.selection, s.mode != .add else { return }
        if let i = s.layer, s.rig.layers[i].locked { return }
        let pos = g.location(in:self), p = pos.applying(matrix.inverted())
        if g.state == .began {
            last = p
            func distance(_ i:Int)->Double { hypot(controls[i].x-pos.x,controls[i].y-pos.y) }
            vertex = controls.indices.min { distance($0) < distance($1) }
            if let v = vertex, distance(v) > 32 { vertex = nil }
            s.checkpoint(); return
        }
        guard g.state == .changed else { s.dirty(); return }
        let dx = p.x-last.x, dy = p.y-last.y
        last = p
        func weight(_ i:Int)->Double {
            if s.mode == .select { return 1 }
            if s.mode == .mesh { return i == vertex ? 1 : 0 }
            let q = controls[i].applying(matrix.inverted())
            return pow(max(0,1-hypot(q.x-p.x,q.y-p.y)/s.radius),s.falloff)*edit.pressure*s.strength
        }
        func apply(_ array:inout [Point]) {
            for i in array.indices where i < controls.count {
                let f = weight(i); array[i].x += dx*f; array[i].y += dy*f
            }
        }
        if s.recording, let i = s.parameter {
            let a = s.rig.parameters[i]
            var pose = s.editingPose(id,a)
            apply(&pose.offsets)
            s.write(pose)
        } else if let i = s.layer {
            var mesh = s.rig.layers[i].mesh; apply(&mesh.vertices)
            if mesh.isValid { s.rig.layers[i].mesh = mesh }
        } else if let i = s.deformer {
            apply(&s.rig.deformers[i].offsets)
        }
        s.dirty()
    }
}

extension Board:UIContextMenuInteractionDelegate {
    func contextMenuInteraction(_ interaction:UIContextMenuInteraction,configurationForMenuAtLocation location:CGPoint) -> UIContextMenuConfiguration? {
        guard s.workspace == .model,let i = s.layer,!s.rig.layers[i].locked else { return nil }
        let l = s.rig.layers[i]
        func distance(_ v:Int)->Double { hypot(location.x-controls[v].x,location.y-controls[v].y) }
        let nearest = controls.indices.min { distance($0) < distance($1) }
        let near = nearest.flatMap { distance($0) <= 32 ? $0 : nil }
        return UIContextMenuConfiguration(identifier:nil,previewProvider:nil) { [weak self] _ in
            guard let self else { return nil }
            var items:[UIMenuElement] = []
            func command(_ title:String,_ operation:@escaping (inout Mesh)->Bool) -> UIAction {
                UIAction(title:title) { [weak self] _ in
                    guard let state = self?.s,let index = state.layer,state.selection == l.id else { return }
                    var mesh = state.rig.layers[index].mesh
                    guard operation(&mesh) else { state.message = "This edit would break the mesh boundary or invert a triangle."; return }
                    state.checkpoint()
                    state.rig.layers[index].mesh = mesh
                }
            }
            if let v = near,!self.s.rig.poses.contains(where:{$0.object == l.id}) {
                items.append(command("Remove interior vertex") { $0.remove(v) })
                items.append(command("Smooth vertex") { $0.smooth([v],strength:0.6) })
            }
            items.append(UIAction(title:"Wrap in deformer") { [weak self] _ in self?.s.createGroup() })
            return UIMenu(title:l.name,children:items)
        }
    }
}
