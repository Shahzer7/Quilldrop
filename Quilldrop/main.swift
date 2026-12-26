import Cocoa
import PDFKit
let prefs = UserDefaults.standard
import UniformTypeIdentifiers

let word = UTType(filenameExtension: "docx")!
let fm = FileManager.default

struct Sheet {
    struct Paper {
        let name:String
        let width:CGFloat
        let height:CGFloat
        init(_ title:String,_ w:CGFloat,_ h:CGFloat,_ unit:CGFloat = 72/25.4) {
            name = title
            width = w*unit
            height = h*unit
        }
    }
    static let sizes = [
        Paper("Letter",8.5,11,72),Paper("A4",210,297),Paper("Legal",8.5,14,72),
        Paper("A3",297,420),Paper("A5",148,210),Paper("A6",105,148),
        Paper("A2",420,594),Paper("B4",250,353),Paper("B5",176,250),
        Paper("Tabloid",11,17,72),Paper("Executive",7.25,10.5,72),
        Paper("Folio",8.5,13,72),Paper("Statement",5.5,8.5,72)
    ]
    var index = prefs.object(forKey:"paper") == nil ? 1 : prefs.integer(forKey:"paper")
    var landscape = prefs.bool(forKey:"landscape")
    var margin = CGFloat(prefs.integer(forKey:"margin"))
    var custom:NSSize?
    var name:String {custom == nil ? Self.sizes[index].name : "Custom"}
    var size:NSSize {
        let paper = Self.sizes[index]
        let portrait = custom ?? NSSize(width:paper.width,height:paper.height)
        return landscape ? NSSize(width:portrait.height,height:portrait.width) : portrait
    }
    var description:String {
        let s = size
        return "\(name)  ·  \(Int((s.width*25.4/72).rounded())) × \(Int((s.height*25.4/72).rounded())) mm"
    }
    init(_ attrs:NSDictionary? = nil) {
        if !Self.sizes.indices.contains(index) {index = 1}
        if margin < 18 {margin = 54}
        guard let attrs,let value = attrs["PaperSize"] as? NSValue else {return}
        let s = value.sizeValue
        let w = min(s.width,s.height), h = max(s.width,s.height)
        guard w >= 200,h < 5000 else {return}
        landscape = s.width > s.height
        if let match = Self.sizes.firstIndex(where:{abs($0.width-w)<1.5 && abs($0.height-h)<1.5}) {index=match}
        else {custom=NSSize(width:w,height:h)}
        if let m = attrs["LeftMargin"] as? NSNumber, m.doubleValue >= 18, m.doubleValue <= 90 {margin=CGFloat(m.doubleValue)}
    }
    func attributes(_ kind:NSAttributedString.DocumentType) -> [NSAttributedString.DocumentAttributeKey:Any] {
        [.documentType:kind,.paperSize:NSValue(size:size),.leftMargin:margin,.rightMargin:margin,.topMargin:margin,.bottomMargin:margin]
    }
    func printInfo() -> NSPrintInfo {
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.orientation = .portrait
        info.paperSize = NSSize(width:min(size.width,size.height),height:max(size.width,size.height))
        info.orientation = landscape ? .landscape : .portrait
        info.topMargin = 0
        info.bottomMargin = 0
        info.leftMargin = 0
        info.rightMargin = 0
        info.isHorizontallyCentered = true
        info.isVerticallyCentered = true
        return info
    }
}

extension NSAttributedString {
    func encoded(_ ext: String, sheet:Sheet = Sheet()) throws -> Data {
        let kind: DocumentType = ext == "docx" ? .officeOpenXML : .rtf
        return try data(from: NSRange(location: 0, length: length), documentAttributes: sheet.attributes(kind))
    }

    func pdf(_ sheet:Sheet = Sheet()) throws -> Data {
        let output = NSMutableData()
        var page = CGRect(origin:.zero,size:sheet.size)
        guard let sink = CGDataConsumer(data: output), let ctx = CGContext(consumer: sink, mediaBox: &page, nil) else { throw CocoaError(.fileWriteUnknown) }
        let storage = NSTextStorage(attributedString:self)
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let margin = sheet.margin
        var next = 0, number = 1
        repeat {
            let box = page.insetBy(dx: margin, dy: margin)
            let column = NSTextContainer(size:box.size)
            column.lineFragmentPadding = 0
            layout.addTextContainer(column)
            let range = layout.glyphRange(for:column)
            guard range.length > 0 || length == 0 else { throw CocoaError(.fileWriteUnknown) }
            ctx.beginPDFPage(nil)
            ctx.saveGState()
            ctx.translateBy(x:0,y:page.height)
            ctx.scaleBy(x:1,y:-1)
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext:ctx,flipped:true)
            layout.drawBackground(forGlyphRange:range,at:box.origin)
            layout.drawGlyphs(forGlyphRange:range,at:box.origin)
            if prefs.bool(forKey:"numbers") {
                let label = String(number) as NSString
                label.draw(at:NSPoint(x:page.width / 2 - 4,y:page.height - 26),withAttributes:[.font:NSFont.systemFont(ofSize:10),.foregroundColor:NSColor.gray])
            }
            NSGraphicsContext.restoreGraphicsState()
            ctx.restoreGState()
            ctx.endPDFPage()
            next = NSMaxRange(range)
            number += 1
        } while next < layout.numberOfGlyphs
        ctx.closePDF()
        return output as Data
    }
}

func decode(_ url: URL, attributes:AutoreleasingUnsafeMutablePointer<NSDictionary?>? = nil) throws -> NSAttributedString {
    if url.pathExtension.lowercased() == "rtfd" { return try NSAttributedString(url:url,options:[.documentType:NSAttributedString.DocumentType.rtfd],documentAttributes:attributes) }
    let type: NSAttributedString.DocumentType = url.pathExtension.lowercased() == "docx" ? .officeOpenXML : .rtf
    return try NSAttributedString(data: Data(contentsOf: url), options: [.documentType: type], documentAttributes: attributes)
}

enum Ink {
    static let symbols = ["folder","square.and.arrow.down","textformat.size","bold","italic","underline","list.bullet","ellipsis.circle","arrow.up.left.and.arrow.down.right","doc.richtext","square.and.arrow.up","plus","envelope","person.2","list.bullet.rectangle","photo","tablecells","magnifyingglass","text.alignleft","text.aligncenter"]
    static let font:NSFont? = {
        guard let url = Bundle.main.url(forResource:"QuilldropInk",withExtension:"ttf") else {return nil}
        CTFontManagerRegisterFontsForURL(url as CFURL,.process,nil)
        return NSFont(name:"QuilldropInk-Regular",size:20)
    }()
    static func icon(_ symbol:String,_ tip:String) -> NSImage {
        guard let font, let index = symbols.firstIndex(of:symbol) else { return NSImage(systemSymbolName:symbol,accessibilityDescription:tip) ?? NSImage() }
        let glyph = String(UnicodeScalar(0xe000+index)!) as NSString
        let image = NSImage(size:NSSize(width:24,height:24),flipped:false) { rect in
            let attrs:[NSAttributedString.Key:Any] = [.font:font,.foregroundColor:NSColor.black]
            let size = glyph.size(withAttributes:attrs)
            glyph.draw(at:NSPoint(x:(24-size.width)/2,y:(24-size.height)/2),withAttributes:attrs)
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = tip
        return image
    }
}
final class InkButton:NSButton {
    var symbol = ""
    var card = false
    var hovering = false
    var tracking:NSTrackingArea?
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking {removeTrackingArea(tracking)}
        tracking = NSTrackingArea(rect:.zero,options:[.mouseEnteredAndExited,.activeInKeyWindow,.inVisibleRect],owner:self,userInfo:nil)
        addTrackingArea(tracking!)
    }
    override func mouseEntered(with event:NSEvent) { hovering = true; needsDisplay = true }
    override func mouseExited(with event:NSEvent) { hovering = false; needsDisplay = true }
    override func draw(_ dirtyRect:NSRect) {
        let active = state == .on
        let primary = symbol == "plus"
        let tint:NSColor = primary ? .white : active ? .controlAccentColor : .labelColor
        let fill:NSColor = primary || active ? .controlAccentColor : .labelColor
        let opacity:CGFloat = primary ? (isHighlighted ? 0.75 : 1) : isHighlighted ? 0.16 : active ? 0.12 : hovering ? 0.07 : 0
        fill.withAlphaComponent(opacity).setFill()
        NSBezierPath(roundedRect:bounds.insetBy(dx:0,dy:1),xRadius:7,yRadius:7).fill()
        let x:CGFloat = card ? 12 : title.isEmpty ? (bounds.width-24)/2 : 4
        if let font = Ink.font, let i = Ink.symbols.firstIndex(of:symbol) {
            let glyph = String(UnicodeScalar(0xe000+i)!) as NSString
            let attrs:[NSAttributedString.Key:Any] = [.font:font,.foregroundColor:tint]
            let size = glyph.size(withAttributes:attrs)
            glyph.draw(at:NSPoint(x:x+(24-size.width)/2,y:(bounds.height-size.height)/2),withAttributes:attrs)
        } else {
            image?.draw(in:NSRect(x:x,y:bounds.midY-12,width:24,height:24))
        }
        if !title.isEmpty {
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingMiddle
            let attrs:[NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:card ? 14 : 13,weight:.semibold),.foregroundColor:card && !primary ? NSColor.labelColor : tint,.paragraphStyle:style]
            let start = x+(card ? 33 : 26)
            let h = (title as NSString).size(withAttributes:attrs).height
            (title as NSString).draw(in:NSRect(x:start,y:(bounds.height-h)/2,width:bounds.width-start-5,height:h+1),withAttributes:attrs)
        }
    }
}

final class Editor: NSWindowController, NSWindowDelegate, NSTextViewDelegate {
    let text = NSTextView()
    let scroll = NSScrollView()
    let status = NSTextField(labelWithString: "")
    let family = NSPopUpButton()
    let size = NSPopUpButton()
    let bar = NSStackView()
    var file: URL?
    var original: URL?
    var modified: Date?
    var dirty = false
    var timer: Timer?
    var picker: NSSharingServicePicker?
    var title: String { file?.lastPathComponent ?? original.map { $0.deletingPathExtension().lastPathComponent + " — Copy" } ?? "Untitled" }
    var content: NSAttributedString { text.attributedString() }

    init(source: URL? = nil) throws {
        var attrs:NSDictionary?
        let loaded = try source.map {try decode($0,attributes:&attrs)}
        sheet = Sheet(attrs)
        let w = NSWindow(contentRect: NSRect(x: 0,y: 0,width: 940,height: 740), styleMask: [.titled,.closable,.resizable,.miniaturizable], backing: .buffered, defer: false)
        super.init(window: w)
        w.delegate = self
        w.collectionBehavior.insert(.fullScreenPrimary)
        w.isReleasedWhenClosed = false
        w.minSize = NSSize(width: 704,height: 400)

        w.center()
        if source?.pathExtension.lowercased() == "docx" { original = source }
        else { file = source }
        modified = stamp()
        let root = w.contentView!

        canvas.wantsLayer = true
        canvas.layer?.backgroundColor = NSColor(srgbRed: 0.943,green: 0.952,blue: 0.967,alpha: 1).cgColor
        w.backgroundColor = .windowBackgroundColor
        bar.spacing = 4
        bar.alignment = .centerY
        family.addItems(withTitles: NSFontManager.shared.availableFontFamilies.filter{$0 != "Quilldrop Ink"}.sorted())
        family.target = self
        family.action = #selector(changeFamily)
        family.widthAnchor.constraint(equalToConstant: 146).isActive = true
        size.addItems(withTitles: [8,9,10,11,12,13,14,15,16,17,18,20,22,24,26,28,32,36,40,48,54,64,72,96].map(String.init))
        size.target = self
        size.action = #selector(changeSize)
        size.widthAnchor.constraint(equalToConstant: 64).isActive = true
        button("textformat.size","Paragraph style",#selector(styleMenu(_:)))
        family.isBordered = false
        size.isBordered = false
        family.setAccessibilityLabel("Font")
        size.setAccessibilityLabel("Font size")
        bar.addArrangedSubview(family)
        bar.addArrangedSubview(size)
        divider()
        button("bold","Bold",#selector(bold))
        button("italic","Italic",#selector(italic))
        button("underline","Underline",#selector(underlineText))
        divider()
        button("list.bullet","Bullets",#selector(bullet))
        button("ellipsis.circle","More options",#selector(more(_:)))
        let space = NSView()
        space.setContentHuggingPriority(.defaultLow, for: .horizontal)
        bar.addArrangedSubview(space)
        setupPaperMenu()
        paperButton.widthAnchor.constraint(equalToConstant:100).isActive = true
        bar.addArrangedSubview(paperButton)
        divider()
        button("square.and.arrow.down","Save (⌘S)",#selector(saveFile))
        button("square.and.arrow.up","Share PDF",#selector(share(_:)))
        status.font = .systemFont(ofSize: 11)
        status.textColor = .secondaryLabelColor
        status.alignment = .center
        for view in [bar,canvas,scroll,status] as [NSView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            (view === scroll ? canvas : root).addSubview(view)
        }
        sheetWidth = scroll.widthAnchor.constraint(equalToConstant:560)
        barHeight = bar.heightAnchor.constraint(equalToConstant:36)
        barHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: root.topAnchor,constant: 8),
            bar.leadingAnchor.constraint(equalTo: root.leadingAnchor,constant: 18),
            bar.trailingAnchor.constraint(equalTo: root.trailingAnchor,constant: -18),
            barHeight,
            canvas.topAnchor.constraint(equalTo: bar.bottomAnchor,constant: 9),
            canvas.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            canvas.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            canvas.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            scroll.topAnchor.constraint(equalTo: canvas.topAnchor,constant: 18),
            scroll.bottomAnchor.constraint(equalTo: canvas.bottomAnchor,constant: -34),
            scroll.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),sheetWidth,
            status.centerXAnchor.constraint(equalTo: canvas.centerXAnchor),
            status.centerYAnchor.constraint(equalTo: canvas.bottomAnchor,constant: -17)
        ])
        root.layoutSubtreeIfNeeded()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.wantsLayer = true
        scroll.layer?.cornerRadius = 3
        text.frame = NSRect(origin:.zero,size:scroll.contentSize)
        text.minSize = NSSize(width: 0,height: 1)
        text.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude,height: CGFloat.greatestFiniteMagnitude)
        text.isVerticallyResizable = true
        text.isHorizontallyResizable = false
        scroll.minMagnification = 0.1
        scroll.maxMagnification = 3
        scroll.allowsMagnification = true
        text.autoresizingMask = []
        text.textContainer?.containerSize = NSSize(width: scroll.contentSize.width,height: CGFloat.greatestFiniteMagnitude)
        text.textContainer?.widthTracksTextView = true
        text.textContainerInset = NSSize(width: 60,height: 54)
        text.isRichText = true
        text.importsGraphics = true
        appearance()
        text.allowsUndo = true
        text.usesFindBar = true
        text.isContinuousSpellCheckingEnabled = true
        text.backgroundColor = .white
        text.font = NSFont(name:"Helvetica Neue",size:14)
        text.textColor = .black
        if let loaded { text.textStorage?.setAttributedString(loaded) }
        scroll.documentView = text
        text.delegate = self
        fitPaper()
        w.makeFirstResponder(text)
        refresh()
        syncFont()
    }
    required init?(coder: NSCoder) { fatalError() }

    func button(_ icon:String,_ tip:String,_ action:Selector,label:String = "") {
        let b = InkButton(title:label,image:Ink.icon(icon,tip),target:self,action:action)
        b.symbol = icon
        b.setAccessibilityLabel(tip)
        b.heightAnchor.constraint(equalToConstant:32).isActive = true
        b.imagePosition = label.isEmpty ? .imageOnly : .imageLeading
        b.bezelStyle = .rounded
        b.isBordered = false
        b.toolTip = tip
        b.widthAnchor.constraint(equalToConstant: label.isEmpty ? 32 : 84).isActive = true
        bar.addArrangedSubview(b)
    }
    func divider() {
        let line = NSBox()
        line.boxType = .separator
        line.widthAnchor.constraint(equalToConstant: 1).isActive = true
        line.heightAnchor.constraint(equalToConstant: 18).isActive = true
        bar.addArrangedSubview(line)
    }
    func refresh() {
        window?.title = title
        window?.isDocumentEdited = dirty
        updateCounts()
        countTimer?.invalidate()
        countTimer = Timer.scheduledTimer(withTimeInterval:0.35,repeats:false) { [weak self] _ in self?.paginate() }
    }
    func updateCounts() {
        var count = 0, characters = 0
        var inside = false
        for ch in text.string {
            characters += 1
            let word = !ch.isWhitespace
            if word && !inside { count += 1 }
            inside = word
        }
        let state = file == nil ? (original == nil ? "" : "Word copy") : (dirty ? "Saving…" : "Saved")
        let words = "\(count) \(count == 1 ? "word" : "words")"
        wordLabel = words + (state.isEmpty ? "" : "   ·   " + state)
        updateStatus()
        status.toolTip = "\(characters) characters   ·   \(max(1,(count+219)/220)) min read"
    }
    func textDidChange(_ notification: Notification) {
        dirty = true
        syncFont()
        draftTimer?.invalidate()
        draftTimer = Timer.scheduledTimer(withTimeInterval:2.5,repeats:false) { [weak self] _ in self?.backup() }
        window?.isDocumentEdited = true
        countTimer?.invalidate()
        countTimer = Timer.scheduledTimer(withTimeInterval:0.35,repeats:false) { [weak self] _ in
            self?.updateCounts()
            self?.paginate()
        }
        timer?.invalidate()
        if file != nil {
            timer = Timer.scheduledTimer(withTimeInterval: 1.5,repeats:false) { [weak self] _ in
                guard let self, self.dirty, let url = self.file else { return }
                _ = self.write(url)
            }
        }
    }
    func textViewDidChangeSelection(_ notification: Notification) { syncFont() }
    func syncFont() {
        let i = text.selectedRange().location
        let attrs = text.selectedRange().length > 0 && i < content.length ? content.attributes(at:i,effectiveRange:nil) : text.typingAttributes
        if let font = attrs[.font] as? NSFont {
            let traits = NSFontManager.shared.traits(of:font)
            for b in bar.arrangedSubviews.compactMap({$0 as? InkButton}) {
                let enabled:Bool
                switch b.symbol {
                case "bold": enabled = traits.contains(.boldFontMask)
                case "italic": enabled = traits.contains(.italicFontMask)
                case "underline": enabled = (attrs[.underlineStyle] as? Int ?? 0) != 0
                default: continue
                }
                b.state = enabled ? .on : .off
                b.needsDisplay = true
            }
            let name = font.familyName?.hasPrefix(".") == true ? "System" : font.familyName ?? ""
            if !name.isEmpty && family.item(withTitle:name) == nil {family.addItem(withTitle:name)}
            family.selectItem(withTitle:name)
            if size.item(withTitle:String(Int(font.pointSize))) == nil {size.addItem(withTitle:String(Int(font.pointSize)))}
            size.selectItem(withTitle:String(Int(font.pointSize)))
        }
    }
    func fonts(_ convert:(NSFont)->NSFont) {
        let range = text.selectedRange()
        if range.length == 0 {
            var attrs = text.typingAttributes
            attrs[.font] = convert(attrs[.font] as? NSFont ?? .systemFont(ofSize:17))
            text.typingAttributes = attrs
        } else if text.shouldChangeText(in:range,replacementString:nil) {
            let copy = NSAttributedString(attributedString:content)
            copy.enumerateAttribute(.font,in:range) { value, span, _ in
                text.textStorage?.addAttribute(.font,value:convert(value as? NSFont ?? .systemFont(ofSize:17)),range:span)
            }
            text.didChangeText()
        }
        window?.makeFirstResponder(text)
        syncFont()
    }
    @objc func changeFamily() { let name = family.titleOfSelectedItem!; fonts { name == "System" ? NSFont.systemFont(ofSize:$0.pointSize) : NSFontManager.shared.convert($0,toFamily:name) } }
    @objc func changeSize() { let n = CGFloat(Int(size.titleOfSelectedItem!)!); fonts { NSFontManager.shared.convert($0,toSize:n) } }
    func toggle(_ trait:NSFontTraitMask) {
        let manager = NSFontManager.shared
        fonts { manager.traits(of:$0).contains(trait) ? manager.convert($0,toNotHaveTrait:trait) : manager.convert($0,toHaveTrait:trait) }
    }
    @objc func bold() { toggle(.boldFontMask) }
    @objc func italic() { toggle(.italicFontMask) }
    @objc func underlineText() { text.underline(nil); syncFont() }
    @objc func more(_ sender:NSButton) {
        let menu = NSMenu()
        for (name,action) in [("Text Color…","orderFrontColorPanel:"),("Align Left","alignLeft:"),("Center","alignCenter:"),("Align Right","alignRight:"),("Justify","alignJustified:")] {
            menu.addItem(withTitle:name,action:Selector(action),keyEquivalent:"")
        }
        menu.addItem(.separator())
        for (name,action) in [("Highlight",#selector(highlightText)),("Numbered List",#selector(numbered)),("Insert Image…",#selector(insertImage)),("Insert Table",#selector(insertTable)),("Export PDF…",#selector(exportPDF)),("Focus Mode",#selector(focusMode))] {
            menu.addItem(withTitle:name,action:action,keyEquivalent:"").target = self
        }
        menu.popUp(positioning:nil,at:NSPoint(x:0,y:sender.bounds.height),in:sender)
    }
    var previewWindow:NSWindow?
    var previewSheet = Sheet()
    var previewDoc:PDFDocument?
    @objc func printPreview() {
        if let previewDoc {runPrint(previewDoc,previewSheet)}
    }
    let canvas = NSView()
    var barHeight:NSLayoutConstraint!
    var sheet = Sheet()
    let paperButton = NSPopUpButton()
    var sheetWidth:NSLayoutConstraint!
    var zoom:CGFloat?
    var updatingPage = false
    var countTimer:Timer?
    var pageCount = 1
    var wordLabel = ""
    func setupPaperMenu() {
        paperButton.removeAllItems()
        for paper in Sheet.sizes {
            paperButton.addItem(withTitle:paper.name)
        }
        if sheet.custom != nil {paperButton.addItem(withTitle:"Custom")}
        paperButton.selectItem(at:sheet.custom == nil ? sheet.index : Sheet.sizes.count)
        paperButton.menu?.addItem(.separator())
        paperButton.addItem(withTitle:"Page Setup…")
        paperButton.target = self
        paperButton.action = #selector(selectPaper)
        paperButton.isBordered = false
        paperButton.setAccessibilityLabel("Paper size")
        paperButton.toolTip = sheet.description
    }
    @objc func selectPaper() {
        let choice = paperButton.indexOfSelectedItem
        guard Sheet.sizes.indices.contains(choice) else {setupPaperMenu();pageSetup();return}
        var next = sheet
        next.index = choice
        next.custom = nil
        applySheet(next)
    }
    @objc func pageSetup() {
        let alert = NSAlert()
        alert.messageText = "Page Setup"
        alert.informativeText = "Applies to this document, PDF export and printing."
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 12
        func field(_ name:String,_ values:[String],_ selected:Int) -> NSPopUpButton {
            let popup = NSPopUpButton()
            popup.addItems(withTitles:values)
            popup.selectItem(at:selected)
            let label = NSTextField(labelWithString:name)
            label.widthAnchor.constraint(equalToConstant:85).isActive = true
            stack.addArrangedSubview(NSStackView(views:[label,popup]))
            return popup
        }
        let titles = Sheet.sizes.map { p in
            p.name + "  (\(Int((p.width*25.4/72).rounded())) × \(Int((p.height*25.4/72).rounded())) mm)"
        }
        let paper = field("Paper", titles + (sheet.custom == nil ? [] : [sheet.description]),sheet.custom == nil ? sheet.index : titles.count)
        let direction = field("Orientation",["Portrait","Landscape"],sheet.landscape ? 1 : 0)
        var margins:[CGFloat] = [36,54,72]
        var labels = ["Narrow  ·  ½ inch","Standard  ·  ¾ inch","Wide  ·  1 inch"]
        if !margins.contains(sheet.margin) {margins.append(sheet.margin);labels.append("Current  ·  \(Int(sheet.margin)) pt")}
        let margin = field("Margins",labels,margins.firstIndex(of:sheet.margin) ?? 1)
        let useDefault = NSButton(checkboxWithTitle:"Use for new documents",target:nil,action:nil)
        stack.addArrangedSubview(useDefault)
        stack.frame.size = stack.fittingSize
        alert.accessoryView = stack
        alert.addButton(withTitle:"Apply")
        alert.addButton(withTitle:"Cancel")
        guard alert.runModal() == .alertFirstButtonReturn else {return}
        var next = sheet
        if paper.indexOfSelectedItem < titles.count {
            next.index = paper.indexOfSelectedItem
            next.custom = nil
        }
        next.landscape = direction.indexOfSelectedItem == 1
        next.margin = margins[margin.indexOfSelectedItem]
        if useDefault.state == .on && next.custom == nil {
            prefs.set(next.index,forKey:"paper")
            prefs.set(next.landscape,forKey:"landscape")
            prefs.set(Int(next.margin),forKey:"margin")
        }
        applySheet(next)
    }
    func applySheet(_ next:Sheet) {
        let changed = next.size != sheet.size || next.margin != sheet.margin
        if changed {
            let previous = sheet
            text.undoManager?.registerUndo(withTarget:self) { editor in editor.applySheet(previous) }
            text.undoManager?.setActionName("Page Setup")
        }
        sheet = next
        setupPaperMenu()
        zoom = nil
        fitPaper()
        if changed && (content.length > 0 || file != nil) {textDidChange(Notification(name:NSText.didChangeNotification))}
        else {refresh()}
        window?.makeFirstResponder(text)
    }
    func windowDidResize(_ notification:Notification) {fitPaper()}
    func windowDidEnterFullScreen(_ notification:Notification) {zoom = nil;fitPaper()}
    func windowDidExitFullScreen(_ notification:Notification) {zoom = nil;fitPaper()}
    func fitPaper() {
        guard !updatingPage, sheetWidth != nil, let root = window?.contentView, scroll.documentView != nil else {return}
        updatingPage = true
        defer {updatingPage = false}
        let available = max(280,root.bounds.width - 44)
        let factor = zoom ?? min(window?.styleMask.contains(.fullScreen) == true ? 2.3 : 1.38, available / sheet.size.width)
        sheetWidth.constant = min(available,ceil(sheet.size.width*factor))
        root.layoutSubtreeIfNeeded()
        scroll.hasHorizontalScroller = sheet.size.width*factor > available + 1
        scroll.setMagnification(factor,centeredAt:.zero)
        text.textContainerInset = NSSize(width:sheet.margin,height:sheet.margin)
        text.textContainer?.widthTracksTextView = false
        text.textContainer?.lineFragmentPadding = 0
        text.textContainer?.containerSize = NSSize(width:sheet.size.width-2*sheet.margin,height:CGFloat.greatestFiniteMagnitude)
        text.minSize = NSSize(width:sheet.size.width,height:sheet.size.height)
        text.setFrameSize(NSSize(width:sheet.size.width,height:sheet.size.height))
        text.sizeToFit()
        text.setFrameSize(NSSize(width:sheet.size.width,height:max(sheet.size.height,text.frame.height)))
        if text.selectedRange().location < 1 || text.frame.height <= sheet.size.height + 2 { text.scroll(.zero) } else { text.scrollRangeToVisible(text.selectedRange()) }
    }
    @objc func zoomIn() {zoom = min(3,scroll.magnification + 0.15);fitPaper()}
    @objc func zoomOut() {zoom = max(0.35,scroll.magnification - 0.15);fitPaper()}
    @objc func fitWidth() {zoom = nil;fitPaper()}
    func paginate() {
        let storage = NSTextStorage(attributedString:content)
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let size = sheet.size
        var pages = 0
        repeat {
            let column = NSTextContainer(size:NSSize(width:size.width-2*sheet.margin,height:size.height-2*sheet.margin))
            column.lineFragmentPadding = 0
            layout.addTextContainer(column)
            let span = layout.glyphRange(for:column)
            pages += 1
            if span.length == 0 || NSMaxRange(span) >= layout.numberOfGlyphs {break}
        } while true
        pageCount = pages
        updateStatus()
    }
    func updateStatus() {
        let pages = "\(pageCount) " + (pageCount == 1 ? "page" : "pages")
        status.stringValue = [wordLabel,pages, sheet.name + (sheet.landscape ? " landscape" : "")].joined(separator:"   ·   ")
    }
    @objc func numbered() {
        let range = (text.string as NSString).paragraphRange(for:text.selectedRange())
        let result = NSMutableAttributedString(attributedString:content.attributedSubstring(from:range))
        var offsets = [0]
        for (i,ch) in result.string.utf16.enumerated() where ch == 10 && i+1 < range.length { offsets.append(i+1) }
        let remove = result.string.hasPrefix("1. ")
        for (i,pos) in offsets.enumerated().reversed() {
            let tail = (result.string as NSString).substring(from:pos)
            if let prefix = tail.range(of:"^([0-9]+[.] |• )",options:.regularExpression) {
                result.deleteCharacters(in:NSRange(location:pos,length:tail[prefix].utf16.count))
            }
            if !remove {
                result.insert(NSAttributedString(string:"\(i+1). ",attributes:pos < result.length ? result.attributes(at:pos,effectiveRange:nil) : text.typingAttributes),at:pos)
            }
        }
        text.insertText(result,replacementRange:range)
    }
    func transform(_ range:NSRange,_ action:(inout [NSAttributedString.Key:Any])->Void) {
        if range.length == 0 {
            var attrs = text.typingAttributes
            action(&attrs)
            text.typingAttributes = attrs
        } else if text.shouldChangeText(in:range,replacementString:nil) {
            NSAttributedString(attributedString:content).enumerateAttributes(in:range) { source,span,_ in
                var attrs = source
                action(&attrs)
                text.textStorage?.setAttributes(attrs,range:span)
            }
            text.didChangeText()
        }
        syncFont()
    }
    @objc func spacing(_ sender:NSMenuItem) {
        let range = (text.string as NSString).paragraphRange(for:text.selectedRange())
        transform(range) { attrs in
            let style = (attrs[.paragraphStyle] as? NSParagraphStyle)?.mutableCopy() as? NSMutableParagraphStyle ?? NSMutableParagraphStyle()
            style.lineHeightMultiple = CGFloat(sender.tag)/100
            attrs[.paragraphStyle] = style
        }
    }
    @objc func highlightText() {
        let range = text.selectedRange()
        let clear = range.length == 0 ? text.typingAttributes[.backgroundColor] != nil : content.attribute(.backgroundColor,at:range.location,effectiveRange:nil) != nil
        transform(range) { $0[.backgroundColor] = clear ? nil : NSColor(srgbRed:1,green:0.92,blue:0.48,alpha:1) }
    }
    static var copied:[NSAttributedString.Key:Any]?
    static let characterKeys:[NSAttributedString.Key] = [.font,.foregroundColor,.backgroundColor,.underlineStyle,.strikethroughStyle]
    @objc func copyStyle() {
        let r = text.selectedRange()
        Editor.copied = r.length > 0 ? content.attributes(at:r.location,effectiveRange:nil) : text.typingAttributes
    }
    @objc func pasteStyle() {
        guard let copied = Editor.copied else {NSSound.beep();return}
        transform(text.selectedRange()) { attrs in for key in Editor.characterKeys {attrs[key] = copied[key]} }
    }
    @objc func clearStyle() {
        transform(text.selectedRange()) { attrs in
            for key in Editor.characterKeys {attrs.removeValue(forKey:key)}
            attrs[.font] = NSFont(name:"Helvetica Neue",size:14)
            attrs[.foregroundColor] = NSColor.black
        }
    }
    @objc func insertDate() {
        text.insertText(Date().formatted(date:.long,time:.omitted),replacementRange:text.selectedRange())
    }
    func appearance() {
        canvas.layer?.backgroundColor = NSColor(white:0.949,alpha:1).cgColor
        text.appearance = NSAppearance(named:.aqua)
        text.usesAdaptiveColorMappingForDarkAppearance = false
    }
    @objc func focusMode() {
        bar.isHidden.toggle()
        status.isHidden = bar.isHidden
        bar.arrangedSubviews.forEach{$0.isHidden = bar.isHidden}
        barHeight.constant = bar.isHidden ? 0 : 36
        window?.makeFirstResponder(text)
    }
    @objc func preview() {
        do {
            guard let doc = PDFDocument(data:try content.pdf(sheet)) else { throw CocoaError(.fileReadCorruptFile) }
            let w = NSWindow(contentRect:NSRect(x:0,y:0,width:650,height:750),styleMask:[.titled,.closable,.resizable],backing:.buffered,defer:false)
            w.isReleasedWhenClosed = false
            w.title = "Print Preview — \(sheet.description) — \(doc.pageCount) " + (doc.pageCount == 1 ? "page" : "pages")
            let view = PDFView()
            view.document = doc
            view.displayMode = .singlePageContinuous
            view.autoScales = true
            previewSheet = sheet
            previewDoc = doc
            let root = w.contentView!
            let printButton = NSButton(title:"Print…",target:self,action:#selector(printPreview))
            printButton.keyEquivalent = "p"
            printButton.keyEquivalentModifierMask = .command
            let details = NSTextField(labelWithString:sheet.description)
            details.textColor = .secondaryLabelColor
            for child in [view,printButton,details] as [NSView] {
                child.translatesAutoresizingMaskIntoConstraints = false
                root.addSubview(child)
            }
            NSLayoutConstraint.activate([
                view.leadingAnchor.constraint(equalTo:root.leadingAnchor),
                view.trailingAnchor.constraint(equalTo:root.trailingAnchor),
                view.topAnchor.constraint(equalTo:root.topAnchor),
                view.bottomAnchor.constraint(equalTo:root.bottomAnchor,constant:-52),
                printButton.trailingAnchor.constraint(equalTo:root.trailingAnchor,constant:-15),
                printButton.centerYAnchor.constraint(equalTo:root.bottomAnchor,constant:-26),
                details.leadingAnchor.constraint(equalTo:root.leadingAnchor,constant:18),
                details.centerYAnchor.constraint(equalTo:printButton.centerYAnchor)
            ])
            w.minSize = NSSize(width:365,height:350)
            root.layoutSubtreeIfNeeded()
            view.autoScales = true
            w.center()
            previewWindow = w
            w.makeKeyAndOrderFront(nil)
        } catch { NSApp.presentError(error) }
    }
    @objc func printPages() {
        do {
            guard let doc = PDFDocument(data:try content.pdf(sheet)) else {throw CocoaError(.fileReadCorruptFile)}
            runPrint(doc,sheet)
        } catch { NSApp.presentError(error) }
    }
    func runPrint(_ doc:PDFDocument,_ sheet:Sheet) {
        do {
            guard let operation = doc.printOperation(for:sheet.printInfo(),scalingMode:.pageScaleNone,autoRotate:false) else { throw CocoaError(.fileReadUnknown) }
            operation.jobTitle = title
            operation.showsPrintPanel = true
            operation.printPanel.options.formUnion([.showsPaperSize,.showsOrientation,.showsScaling,.showsPreview])
            operation.run()
        } catch { NSApp.presentError(error) }
    }
    @objc func replacePanel() {
        let item = NSMenuItem()
        item.tag = Int(NSTextFinder.Action.showReplaceInterface.rawValue)
        text.performTextFinderAction(item)
    }
    @objc func insertImage() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png,.jpeg,.tiff,.heic]
        guard panel.runModal() == .OK,let url=panel.url,let image=NSImage(contentsOf:url) else { return }
        addImage(image)
    }
    func addImage(_ image:NSImage) {
        let scale = min(1,(sheet.size.width-2*sheet.margin-4)/max(image.size.width,1),(sheet.size.height-2*sheet.margin-24)/max(image.size.height,1))
        let scaled = NSImage(size:NSSize(width:image.size.width*scale,height:image.size.height*scale))
        scaled.lockFocus()
        image.draw(in:NSRect(origin:.zero,size:scaled.size))
        scaled.unlockFocus()
        guard let data = scaled.tiffRepresentation else {return}
        let wrapper = FileWrapper(regularFileWithContents:data)
        wrapper.preferredFilename = UUID().uuidString + ".tiff"
        let attachment = NSTextAttachment(fileWrapper:wrapper)
        attachment.attachmentCell = NSTextAttachmentCell(imageCell:scaled)
        let result = NSMutableAttributedString(string:"\n")
        result.append(NSAttributedString(attachment:attachment))
        result.append(NSAttributedString(string:"\n",attributes:[.font:NSFont.systemFont(ofSize:16)]))
        text.insertText(result,replacementRange:text.selectedRange())
    }
    @objc func insertTable() {
        let table = NSTextTable()
        table.numberOfColumns = 3
        table.collapsesBorders = true
        let result = NSMutableAttributedString(string:"\n")
        for r in 0..<4 {
            for c in 0..<3 {
                let block = NSTextTableBlock(table:table,startingRow:r,rowSpan:1,startingColumn:c,columnSpan:1)
                block.setWidth(6,type:.absoluteValueType,for:.padding)
                block.setWidth(1,type:.absoluteValueType,for:.border)
                block.setBorderColor(NSColor(white:0.8,alpha:1))
                block.setValue(33.33,type:.percentageValueType,for:.width)
                if r == 0 { block.backgroundColor = NSColor(srgbRed:0.88,green:0.93,blue:1,alpha:1) }
                let style = NSMutableParagraphStyle()
                style.textBlocks = [block]
                let title = r == 0 ? "Column \(c+1)" : " "
                result.append(NSAttributedString(string:title+"\n",attributes:[.paragraphStyle:style,.font:NSFont.systemFont(ofSize:14,weight:r == 0 ? .semibold : .regular),.foregroundColor:NSColor.black]))
            }
        }
        result.append(NSAttributedString(string:"\n",attributes:[.font:NSFont.systemFont(ofSize:16)]))
        text.insertText(result,replacementRange:text.selectedRange())
    }
    @objc func bullet() {
        let range = (text.string as NSString).paragraphRange(for:text.selectedRange())
        let lines = (text.string as NSString).substring(with:range)
        let result = NSMutableAttributedString(attributedString:content.attributedSubstring(from:range))
        var offsets = [0]
        for (i,ch) in lines.utf16.enumerated() where ch == 10 && i+1 < range.length { offsets.append(i+1) }
        for pos in offsets.reversed() {
            if (result.string as NSString).substring(from:pos).hasPrefix("• ") { result.deleteCharacters(in:NSRange(location:pos,length:2)) }
            else { result.insert(NSAttributedString(string:"• ",attributes:pos < result.length ? result.attributes(at:pos,effectiveRange:nil) : text.typingAttributes),at:pos) }
        }
        text.insertText(result,replacementRange:range)
    }
    @objc func style(_ sender:NSMenuItem) {
        let index = sender.tag
        if text.selectedRange().length == 0 {
            text.setSelectedRange((text.string as NSString).paragraphRange(for:text.selectedRange()))
        }
        fonts { _ in NSFont.systemFont(ofSize:[17,32,23,18][index],weight:[.regular,.bold,.semibold,.medium][index]) }
    }
    @objc func styleMenu(_ sender:NSButton) {
        let menu = NSMenu()
        for (i,title) in ["Body","Title","Heading","Subheading"].enumerated() {
            let item = menu.addItem(withTitle:title,action:#selector(style(_:)),keyEquivalent:"")
            item.tag = i
            item.target = self
        }
        menu.popUp(positioning:nil,at:NSPoint(x:0,y:sender.bounds.height),in:sender)
    }
    var requiresPackage:Bool {
        var found = false
        content.enumerateAttributes(in:NSRange(location:0,length:content.length)) { attrs,_,stop in
            if attrs[.attachment] != nil || (attrs[.paragraphStyle] as? NSParagraphStyle)?.textBlocks.isEmpty == false {
                found = true
                stop.pointee = true
            }
        }
        return found
    }
    func stamp() -> Date? { try? file?.resourceValues(forKeys:[.contentModificationDateKey]).contentModificationDate }
    func warn(_ message:String) {
        let alert = NSAlert()
        alert.messageText = message
        alert.runModal()
    }
    @objc func openFile() { delegate.openPanel() }
    @objc func saveFile() { _ = save() }
    @objc func saveAs() { _ = choose() }
    func save() -> Bool { if requiresPackage && file?.pathExtension.lowercased() != "rtfd" { return choose() }; if let file { return write(file) }; return choose() }
    weak var savePanel:NSSavePanel?
    var formats:[UTType] = []
    @objc func formatChanged(_ sender:NSPopUpButton) {
        guard let panel = savePanel else { return }
        let type = formats[sender.indexOfSelectedItem]
        let stem = (panel.nameFieldStringValue as NSString).deletingPathExtension
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue = stem + "." + (type.preferredFilenameExtension ?? "rtf")
    }
    func choose() -> Bool {
        let panel = NSSavePanel()
        savePanel = panel
        formats = requiresPackage ? [.rtfd] : [.rtf,word,.rtfd]
        let popup = NSPopUpButton()
        for type in formats {
            popup.addItem(withTitle:type == .rtfd ? "Rich Text with Media (.rtfd)" : type == word ? "Word (.docx)" : "Rich Text (.rtf)")
        }
        popup.target = self
        popup.action = #selector(formatChanged(_:))
        let desired = (file ?? original)?.pathExtension.lowercased()
        popup.selectItem(at:formats.firstIndex(where:{$0.preferredFilenameExtension == desired}) ?? 0)
        let row = NSStackView(views:[NSTextField(labelWithString:"Format"),popup])
        row.frame.size = row.fittingSize
        panel.accessoryView = row
        panel.isExtensionHidden = false
        if requiresPackage { panel.message = "Save as a rich text package to preserve images and tables." }
        panel.nameFieldStringValue = file?.deletingPathExtension().lastPathComponent ?? title
        let type = formats[popup.indexOfSelectedItem]
        panel.allowedContentTypes = [type]
        panel.nameFieldStringValue += "." + (type.preferredFilenameExtension ?? "rtf")
        guard panel.runModal() == .OK, let url = panel.url else { return false }
        return write(url)
    }
    var recoveryURL:URL?
    var draftTimer:Timer?
    static var drafts:URL {
        fm.urls(for:.applicationSupportDirectory,in:.userDomainMask)[0].appendingPathComponent("Quilldrop/Drafts",isDirectory:true)
    }
    func backup() {
        guard dirty else { return }
        let url = recoveryURL ?? Self.drafts.appendingPathComponent(UUID().uuidString + ".rtfd")
        do {
            try fm.createDirectory(at:Self.drafts,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
            let package = try content.fileWrapper(from:NSRange(location:0,length:content.length),documentAttributes:sheet.attributes(.rtfd))
            try package.write(to:url,options:.atomic,originalContentsURL:nil)
            recoveryURL = url
            if file == nil { updateStatus() }
        } catch {status.stringValue = "Draft backup failed   ·   Save with ⌘S"}
    }
    func clearDraft() {
        draftTimer?.invalidate()
        if let recoveryURL { try? fm.removeItem(at:recoveryURL) }
        recoveryURL = nil
    }
    func write(_ url:URL) -> Bool {
        timer?.invalidate()
        if requiresPackage && url.pathExtension.lowercased() != "rtfd" {
            status.stringValue = "Images and tables need a new .rtfd file   ·   Save with ⌘S"
            return false
        }
        if delegate.editors.contains(where: { $0 !== self && $0.file?.standardizedFileURL == url.standardizedFileURL }) {
            warn("This file is open in another window. Choose a different name.")
            return false
        }
        if let original, original.resolvingSymlinksInPath().path.lowercased() == url.resolvingSymlinksInPath().path.lowercased() {
            warn("Choose another name to keep the original Word file safe.")
            return false
        }
        if url == file && modified != stamp() {
            warn("The file changed outside Quilldrop. Use Save As to keep both versions.")
            return false
        }
        do {
            if url.pathExtension.lowercased() == "rtfd" {
                let wrapper = try content.fileWrapper(from:NSRange(location:0,length:content.length),documentAttributes:sheet.attributes(.rtfd))
                try wrapper.write(to:url,options:.atomic,originalContentsURL:nil)
            } else {
                try content.encoded(url.pathExtension.lowercased(),sheet:sheet).write(to:url,options:.atomic)
            }
            if file != url && Bundle.main.bundleIdentifier != nil { NSDocumentController.shared.noteNewRecentDocumentURL(url) }
            file = url
            modified = stamp()
            clearDraft()
            dirty = false
            window?.title = title
            window?.isDocumentEdited = false
            updateCounts()
            return true
        } catch { NSApp.presentError(error); return false }
    }
    @objc func exportPDF() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        panel.nameFieldStringValue = (title as NSString).deletingPathExtension + ".pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try content.pdf(sheet).write(to:url,options:.atomic) } catch { NSApp.presentError(error) }
    }
    @objc func share(_ sender:NSButton) {
        do {
            let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try fm.createDirectory(at:dir,withIntermediateDirectories:true)
            let url = dir.appendingPathComponent((title as NSString).deletingPathExtension + ".pdf")
            try content.pdf(sheet).write(to:url)
            picker = NSSharingServicePicker(items:[url])
            picker?.show(relativeTo:sender.bounds,of:sender,preferredEdge:.minY)
        } catch { NSApp.presentError(error) }
    }
    func canClose() -> Bool {
        guard dirty else { return true }
        timer?.invalidate()
        let a = NSAlert()
        a.messageText = "Save changes to “\(title)”?"
        for name in ["Save","Cancel","Discard Changes"] { a.addButton(withTitle:name) }
        switch a.runModal() {
        case .alertFirstButtonReturn: return save()
        case .alertThirdButtonReturn: return true
        default: return false
        }
    }
    func windowShouldClose(_ sender:NSWindow) -> Bool { canClose() }
    func windowWillClose(_ notification:Notification) { clearDraft(); previewWindow?.close(); timer?.invalidate(); delegate.editors.removeAll { $0 === self } }
}

final class App: NSObject, NSApplicationDelegate {
    var editors = [Editor]()
    var home:NSWindow?
    var recent = [URL]()
    @objc func start() {
        home?.close()
        let w = NSWindow(contentRect:NSRect(x:0,y:0,width:760,height:470),styleMask:[.titled,.closable,.miniaturizable,.fullSizeContentView],backing:.buffered,defer:false)
        home = w
        w.titlebarAppearsTransparent = true
        w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false
        w.title = "Quilldrop"
        let root = w.contentView!
        func label(_ value:String,_ x:Int,_ y:Int,_ width:Int,_ size:CGFloat,_ weight:NSFont.Weight = .regular) {
            let l = NSTextField(labelWithString:value)
            l.frame = NSRect(x:x,y:y,width:width,height:Int(size*1.5))
            l.font = .systemFont(ofSize:size,weight:weight)
            if weight == .regular { l.textColor = .secondaryLabelColor }
            root.addSubview(l)
        }
        let icon = NSImageView(frame:NSRect(x:24,y:336,width:90,height:90))
        icon.image = NSApp.applicationIconImage
        root.addSubview(icon)
        label("Quilldrop",119,355,250,28,.bold)
        
        func row(_ name:String,_ symbol:String,_ x:Int,_ y:Int,_ action:Selector,_ tag:Int) -> NSButton {
            let b = InkButton(title:name,image:Ink.icon(symbol,name),target:self,action:action)
            b.symbol = symbol
            b.card = true
            b.isBordered = false
            b.setAccessibilityLabel(name)
            b.frame = NSRect(x:x,y:y,width:308,height:40)
            b.imagePosition = .imageLeading
            b.bezelStyle = .rounded
            b.controlSize = .large
            b.font = .systemFont(ofSize:14,weight:.medium)
            b.tag = tag
            b.lineBreakMode = .byTruncatingMiddle
            root.addSubview(b)
            return b
        }
        row("Blank document","plus",36,272,#selector(newFile),0).keyEquivalent = "\r"
        _ = row("Open a file…","folder",36,225,#selector(openPanel),0)
        label("Templates",40,175,280,15,.semibold)
        for (i,name) in ["Letter","Meeting notes","Project brief"].enumerated() {
            _ = row(name,["envelope","person.2","list.bullet.rectangle"][i],36,127-i*45,#selector(template(_:)),i)
        }
        let separator = NSBox(frame:NSRect(x:378,y:36,width:1,height:390))
        separator.boxType = .separator
        root.addSubview(separator)
        label("Recent documents",410,376,320,21,.semibold)
        recent = Array(NSDocumentController.shared.recentDocumentURLs.filter{fm.fileExists(atPath:$0.path)}.prefix(6))
        if recent.isEmpty {
            label("No recent documents",410,330,305,14)
        }
        for (i,url) in recent.enumerated() {
            let b = row(url.lastPathComponent,"doc.text",408,318-46*i,#selector(reopen(_:)),i)
            b.toolTip = url.path
        }
        if !recent.isEmpty {
            let clear = NSButton(title:"Clear Recent List",target:self,action:#selector(clearList))
            clear.frame = NSRect(x:410,y:35,width:165,height:30)
            clear.isBordered = false
            root.addSubview(clear)
        }
        w.center()
        w.makeKeyAndOrderFront(nil)
    }
    @objc func clearList() { NSDocumentController.shared.clearRecentDocuments(nil);start() }
    @objc func reopen(_ sender:NSButton) { open(recent[sender.tag]) }
    @objc func template(_ sender:NSButton) {
        let date = Date().formatted(date:.long,time:.omitted)
        let sections = [
            ["Your name",date,"Dear [name],","Write your message here.","Best wishes,\nYour name"],
            ["Meeting notes",date,"Attendees","Add names here.","Discussion","• First topic","Decisions","• Decision and reason","Next steps","• Owner, task and due date"],
            ["Project brief",date,"Goal","What should change?","Audience","Who is this for?","Deliverables","• First deliverable","Timeline","Add milestones and dates."]
        ][sender.tag]
        let doc = NSMutableAttributedString()
        for (i,line) in sections.enumerated() {
            let heading = sender.tag != 0 && i > 1 && i%2 == 0
            let font = NSFont.systemFont(ofSize:i == 0 ? 33 : heading ? 20 : 16,weight:i == 0 ? .bold : heading ? .semibold : .regular)
            let para = NSMutableParagraphStyle()
            para.paragraphSpacing = heading ? 5 : 16
            doc.append(NSAttributedString(string:line+"\n",attributes:[.font:font,.paragraphStyle:para,.foregroundColor:heading ? NSColor(srgbRed:0.1,green:0.32,blue:0.66,alpha:1) : NSColor.black]))
        }
        newFile()
        editors.last?.text.insertText(doc,replacementRange:NSRange(location:0,length:0))
        editors.last?.text.scrollToBeginningOfDocument(nil)
    }
    @objc func settings() {
        let a = NSAlert()
        a.messageText = "Quilldrop Settings"
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 10
        func choice(_ name:String,_ titles:[String],_ index:Int)->NSPopUpButton {
            let popup = NSPopUpButton()
            popup.addItems(withTitles:titles)
            popup.selectItem(at:index)
            stack.addArrangedSubview(NSStackView(views:[NSTextField(labelWithString:name),popup]))
            return popup
        }
        let paper = choice("New documents",Sheet.sizes.map{$0.name},Sheet().index)
        let margins = [36,54,72]
        let margin = choice("Margins",["½ inch","¾ inch","1 inch"],margins.firstIndex(of:prefs.integer(forKey:"margin")) ?? 1)
        let numbers = NSButton(checkboxWithTitle:"Page numbers in PDFs and print",target:nil,action:nil)
        numbers.state = prefs.bool(forKey:"numbers") ? .on : .off
        stack.addArrangedSubview(numbers)
        let launch = NSButton(checkboxWithTitle:"Show welcome window on launch",target:nil,action:nil)
        launch.state = prefs.bool(forKey:"welcome") ? .on : .off
        stack.addArrangedSubview(launch)
        stack.frame.size = stack.fittingSize
        a.accessoryView = stack
        a.addButton(withTitle:"Apply")
        a.addButton(withTitle:"Cancel")
        guard a.runModal() == .alertFirstButtonReturn else {return}
        prefs.set(paper.indexOfSelectedItem,forKey:"paper")
        prefs.set(margins[margin.indexOfSelectedItem],forKey:"margin")
        prefs.set(numbers.state == .on,forKey:"numbers")
        prefs.set(launch.state == .on,forKey:"welcome")
        if home?.isVisible == true {start()}
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        prefs.register(defaults:["margin":54,"welcome":false,"paper":1])
        let main = NSMenu()
        func group(_ name:String,_ commands:[(String,String,String)]) {
            let sub = NSMenu(title:name)
            main.addItem(withTitle:name,action:nil,keyEquivalent:"").submenu = sub
            for (title,action,key) in commands {
                if title.isEmpty { sub.addItem(.separator()); continue }
                let item = sub.addItem(withTitle:title,action:Selector(action),keyEquivalent:key.lowercased())
                if key.lowercased() != key { item.keyEquivalentModifierMask = [.command,.shift] }
            }
        }
        group("Quilldrop",[("About Quilldrop","orderFrontStandardAboutPanel:",""),("Settings…","settings",","),("Hide Quilldrop","hide:","h"),("Quit Quilldrop","terminate:","q")])
        group("File",[("Templates & Recent Files","start","N"),("New","newFile","n"),("Open…","openPanel","o"),("Close","performClose:","w"),("","",""),("Save","saveFile","s"),("Save As…","saveAs","S"),("Export PDF…","exportPDF","E"),("Page Setup…","pageSetup",""),("Print Preview","preview","P"),("Print…","printPages","p")])
        group("Edit",[("Undo","undo:","z"),("Redo","redo:","Z"),("","",""),("Cut","cut:","x"),("Copy","copy:","c"),("Paste","paste:","v"),("Select All","selectAll:","a"),("Find…","performFindPanelAction:","f")])
        main.items.last?.submenu?.items.last?.tag = 1
        main.items.last?.submenu?.addItem(withTitle:"Find and Replace…",action:#selector(Editor.replacePanel),keyEquivalent:"h").keyEquivalentModifierMask = [.command,.option]
        group("Insert",[("Image…","insertImage",""),("Table (3 × 4)","insertTable",""),("Bullets","bullet",""),("Numbered List","numbered",""),("Date","insertDate","")])
        group("View",[("Zoom In","zoomIn","="),("Zoom Out","zoomOut","-"),("Fit Width","fitWidth","0"),("Toggle Focus Mode","focusMode","F"),("Enter Full Screen","toggleFullScreen:","f")])
        main.items.last?.submenu?.items.last?.keyEquivalentModifierMask = [.control,.command]
        group("Format",[("Bold","bold","b"),("Italic","italic","i"),("Underline","underlineText","u"),("Text Color…","orderFrontColorPanel:","C")])
        let format = main.items.last!.submenu!
        format.addItem(.separator())
        for (name,action,key) in [("Align Left","alignLeft:","l"),("Center","alignCenter:","e"),("Align Right","alignRight:","r"),("Justify","alignJustified:","j"),("Highlight","highlightText",""),("Clear Formatting","clearStyle","")] {
            format.addItem(withTitle:name,action:Selector(action),keyEquivalent:key)
        }
        let lineMenu = NSMenu(title:"Line Spacing")
        format.addItem(withTitle:"Line Spacing",action:nil,keyEquivalent:"").submenu = lineMenu
        for (name,value) in [("Single",100),("1.15",115),("1.5",150),("Double",200)] {
            lineMenu.addItem(withTitle:name,action:#selector(Editor.spacing(_:)),keyEquivalent:"").tag = value
        }
        for (name,action,key) in [("Copy Formatting","copyStyle","c"),("Paste Formatting","pasteStyle","v")] {
            format.addItem(withTitle:name,action:Selector(action),keyEquivalent:key).keyEquivalentModifierMask = [.command,.option]
        }
        group("Window",[("Minimize","performMiniaturize:","m"),("Zoom","performZoom:","")])
        NSApp.windowsMenu = main.items.last?.submenu
        NSApp.mainMenu = main
        let drafts = (try? fm.contentsOfDirectory(at:Editor.drafts,includingPropertiesForKeys:nil)) ?? []
        for url in drafts where url.pathExtension == "rtfd" {
            var attrs:NSDictionary?
            guard let copy = try? decode(url,attributes:&attrs),let editor = try? Editor() else { continue }
            editor.sheet = Sheet(attrs)
            editor.setupPaperMenu()
            editor.fitPaper()
            editor.recoveryURL = url
            editor.text.textStorage?.setAttributedString(copy)
            editor.dirty = true
            editor.refresh()
            editor.window?.title = "Recovered draft"
            editors.append(editor)
            editor.showWindow(nil)
        }
        if editors.isEmpty { prefs.bool(forKey:"welcome") ? start() : newFile() }
        NSApp.activate(ignoringOtherApps:true)
    }
    @objc func newFile() { open(nil) }
    @objc func openPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.rtf,word,.rtfd]
        if panel.runModal() == .OK, let url = panel.url { open(url) }
    }
    func application(_ sender:NSApplication,open urls:[URL]) { urls.forEach { open($0) } }
    func open(_ url:URL?) {
        if let url,let editor = editors.first(where:{$0.file == url}) { editor.showWindow(nil);return }
        do {
            let editor = try Editor(source:url)
            home?.orderOut(nil)
            if let prev = editors.last?.window?.frame { editor.window?.cascadeTopLeft(from:NSPoint(x:prev.minX+18,y:prev.maxY-18)) }
            if let url { NSDocumentController.shared.noteNewRecentDocumentURL(url) }
            editors.append(editor)
            editor.showWindow(nil)
        } catch { NSApp.presentError(error) }
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool { if editors.isEmpty { prefs.bool(forKey:"welcome") ? start() : newFile() }; return true }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        for editor in editors where editor.dirty {
            editor.showWindow(nil)
            if !editor.canClose() { return .terminateCancel }
        }
        editors.forEach{$0.clearDraft()}
        return .terminateNow
    }
}

let app = NSApplication.shared
app.appearance = NSAppearance(named: .aqua)
let delegate = App()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
