import Foundation
prefs.register(defaults:["margin":54,"paper":1])
let directory = URL(fileURLWithPath:CommandLine.arguments[1])
precondition(Ink.font != nil)
let sample = NSAttributedString(string:String(repeating:"One line of text.\n",count:120),attributes:[.font:NSFont.boldSystemFont(ofSize:14)])
for index in Sheet.sizes.indices {
    for horizontal in [false,true] {
        var paper = Sheet()
        paper.index = index
        paper.landscape = horizontal
        let data = try sample.pdf(paper)
        let doc = PDFDocument(data:data)!
        let bounds = doc.page(at:0)!.bounds(for:.mediaBox)
        precondition(abs(bounds.width-paper.size.width)<0.1 && abs(bounds.height-paper.size.height)<0.1)
        precondition(doc.string!.components(separatedBy:"One line").count == 121)
        if [0,1,2,3].contains(index) {
            for ext in ["rtf","docx"] {
                let file = directory.appendingPathComponent("test."+ext)
                let original = try sample.encoded(ext,sheet:paper)
                try original.write(to:file)
                let reopened = try Editor(source:file)
                precondition(reopened.sheet.index == index && reopened.sheet.landscape == horizontal)
                precondition(reopened.content.string.hasPrefix("One line"))
                let font = reopened.content.attribute(.font,at:0,effectiveRange:nil) as! NSFont
                precondition(NSFontManager.shared.traits(of:font).contains(.boldFontMask))
                if ext == "docx" {precondition(reopened.original == file && reopened.file == nil)}
            }
        }
    }
}
let test = try Editor()
test.text.insertText("First\nSecond",replacementRange:NSRange(location:0,length:0))
test.text.selectAll(nil)
test.numbered()
precondition(test.text.string == "1. First\n2. Second")
test.text.selectAll(nil)
test.highlightText()
precondition(test.content.attribute(.backgroundColor,at:0,effectiveRange:nil) != nil)
test.text.setSelectedRange(NSRange(location:test.content.length,length:0))
test.insertTable()
precondition(test.requiresPackage)
print("Passed 26 PDF layouts, 16 editable round trips, numbered lists, highlighting and table detection.")
