import XCTest
import Foundation
import RigCore

final class InterchangeTests:XCTestCase {
    func testExpressionAndMotion() throws {
        var rig = Rig()
        var p = Parameter(name:"ParamAngleX")
        p.value = 0.75
        p.keys = [Key(time:0,value:0,curve:.easeInOut), Key(time:1,value:1,curve:.step),Key(time:2,value:-1)]
        rig.parameters = [p]
        let exp = try Interchange.expression(rig)
        rig.parameters[0].value = 0
        XCTAssertEqual(try Interchange.applying(exp,to:rig).parameters[0].value,0.75)
        let data = try Interchange.motion(rig)
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with:data) as? [String:Any])
        let meta = try XCTUnwrap(obj["Meta"] as? [String:Any])
        XCTAssertEqual(meta["TotalPointCount"] as? Int,6)
        XCTAssertEqual(meta["TotalSegmentCount"] as? Int,3)
        let curves = try XCTUnwrap(obj["Curves"] as? [[String:Any]])
        let values = try XCTUnwrap(curves[0]["Segments"] as? [Double])
        XCTAssertEqual(values.map{($0*300).rounded()},[0,0,300,100,0,200,300,300,300,600,600,-300,0,900,-300])
        rig.parameters[0].name = "Different"
        XCTAssertThrowsError(try Interchange.applying(exp,to:rig))
    }
}
