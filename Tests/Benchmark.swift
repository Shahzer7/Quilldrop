// Measures synchronous work in the editor change handler, excluding layout after idle.
prefs.register(defaults:["margin":54,"paper":1])
let bench = try Editor()
bench.text.string = String(repeating:"A short line of sample text.\n",count:2000)
let event = Notification(name:NSText.didChangeNotification)
bench.textDidChange(event)
var samples:[Double] = []
for _ in 0..<5 {
    let start = ProcessInfo.processInfo.systemUptime
    for _ in 0..<50 {bench.textDidChange(event)}
    samples.append((ProcessInfo.processInfo.systemUptime-start)*1000)
}
print("Median milliseconds per 50 notifications:",samples.sorted()[2])
