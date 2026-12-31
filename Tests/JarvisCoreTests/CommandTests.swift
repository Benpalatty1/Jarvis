import Testing
@testable import JarvisCore

@Test(arguments: [
    ("Play headlines by Drake.", Command.play("headlines by drake")),
    ("play", .resume),
    ("Resume.", .resume),
    ("Pause.", .pause),
    ("Please pause", .pause),
    ("Next song", .next),
    ("Skip", .next),
    ("Previous", .previous),
    ("Previous song.", .previous),
    ("Volume up", .volumeUp),
    ("Volume down.", .volumeDown),
    ("Volume 30%.", .volume(30)),
    ("volume 250", .volume(100)),
    ("Open YouTube.com.", .open("youtube.com")),
    ("Run Start Pomodoro", .run("start pomodoro")),
    ("Openyoutube.com.", .open("youtube.com")),
    ("OpenBBC.co.uk", .open("bbc.co.uk")),
    ("Please, open safari.", .open("safari")),
    ("Open notes, please.", .open("notes")),
    ("Volume, 50%.", .volume(50)),
    ("Set the volume to 50.", .volume(50)),
    ("delete my files", .unknown("delete my files")),
    ("opening", .unknown("opening")),
    ("  . ", .nothing),
    ("", .nothing),
])
func parsesTranscript(transcript: String, expected: Command) {
    #expect(parse(transcript) == expected)
}
