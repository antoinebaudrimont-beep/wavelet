import QtQuick

Canvas {
    id: glyph
    property string shape
    property color ink: "#f7f7ff"
    onShapeChanged: requestPaint()
    onInkChanged: requestPaint()
    onPaint: {
        const c = getContext("2d")
        c.reset()
        c.scale(width/24, height/24)
        c.lineWidth = 1.9
        c.strokeStyle = ink
        c.fillStyle = ink
        c.lineJoin = c.lineCap = "round"
        function path(p, fill) {
            c.beginPath()
            c.moveTo(p[0],p[1])
            for (let i=2;i<p.length;i+=2) c.lineTo(p[i],p[i+1])
            if (fill) c.fill()
            else c.stroke()
        }
        function circle(x,y,r,fill) {
            c.beginPath(); c.arc(x,y,r,0,Math.PI*2)
            if (fill) c.fill()
            else c.stroke()
        }
        switch (shape) {
        case "clock": circle(12,12,9); path([12,6,12,12,16,14]); break
        case "check": path([4,12,10,18,21,6]); break
        case "up": path([6,15,12,9,18,15]); break
        case "play": path([6,3,21,12,6,21],true); break
        case "stop": c.roundedRect(5,5,14,14,2,2); c.fill(); break
        case "next": case "previous":
            if (shape === "previous") { c.translate(24,0); c.scale(-1,1) }
            path([5,4,17,12,5,20],true); path([18,5,18,19]); break
        case "heart": case "loved":
            c.beginPath(); c.moveTo(12,21)
            c.bezierCurveTo(-7,9,6,-1,12,7); c.bezierCurveTo(18,-1,31,9,12,21)
            if (shape === "loved") c.fill()
            else c.stroke()
            break
        case "speaker": case "mute":
            path([2,9,6,9,12,4,12,20,6,15,2,15,2,9])
            if (shape === "mute") { path([16,9,22,15]); path([16,15,22,9]) }
            else for (let r of [5,9]) { c.beginPath(); c.arc(12,12,r,-0.83,0.83); c.stroke() }
            break
        case "bluetooth": path([5,6,18,17,11,22,11,2,18,7,5,18]); break
        case "close": path([6,6,18,18]); path([18,6,6,18]); break
        case "search": circle(10,10,7); path([15,15,21,21]); break
        case "more": for(let x of [5,12,19]) circle(x,12,1.7,true); break
        case "add": path([12,4,12,20]); path([4,12,20,12]); break
        case "down": path([6,9,12,15,18,9]); break
        case "list": for(let y of [5,12,19]) {path([9,y,21,y]); circle(4,y,1.2,true)} break
        case "expand":
            path([3,9,3,3,9,3]); path([15,3,21,3,21,9])
            path([3,15,3,21,9,21]); path([15,21,21,21,21,15]); break
        case "signal":
            for (let i=0;i<5;i++) {let h=[3,7,5,9,3][i];path([4+i*4,12-h,4+i*4,12+h])}
            break
        }
    }
}
