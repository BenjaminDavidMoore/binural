import Foundation

struct AlbumTrack: Identifiable, Equatable {
    let title: String
    let url: URL
    var id: URL { url }
}

struct Album: Identifiable, Equatable {
    let id: String
    let title: String
    let artist: String
    let description: String
    let license: String
    let source: URL
    let tracks: [AlbumTrack]
}

// All tracks streamed from the Internet Archive. Licenses verified against each
// album's archive.org metadata. Same catalogue as the web app's albums.ts.
private let ZAB_CC = "CC BY 4.0"
private let LEE_CC = "CC BY 3.0"
private let CYL = "https://archive.org/download/Cylinders-15736"
private let DTV = "https://archive.org/download/ChrisZabriskieDirectToVideo"
private let MFP1 = "https://archive.org/download/LeeRosevere_MusicForPodcasts"
private let MFP2 = "https://archive.org/download/MusicForPodcasts02"

private func track(_ title: String, _ base: String, _ file: String) -> AlbumTrack {
    AlbumTrack(title: title, url: URL(string: "\(base)/\(file)")!)
}

let ALBUMS: [Album] = [
    Album(id: "zabriskie-cylinders", title: "Cylinders", artist: "Chris Zabriskie", description: "Minimal ambient piano",
          license: ZAB_CC, source: URL(string: "https://archive.org/details/Cylinders-15736")!, tracks: [
        track("Cylinder One", CYL, "Chris_Zabriskie_-_01_-_Cylinder_One.mp3"),
        track("Cylinder Two", CYL, "Chris_Zabriskie_-_02_-_Cylinder_Two.mp3"),
        track("Cylinder Three", CYL, "Chris_Zabriskie_-_03_-_Cylinder_Three.mp3"),
        track("Cylinder Four", CYL, "Chris_Zabriskie_-_04_-_Cylinder_Four.mp3"),
        track("Cylinder Five", CYL, "Chris_Zabriskie_-_05_-_Cylinder_Five.mp3"),
        track("Cylinder Six", CYL, "Chris_Zabriskie_-_06_-_Cylinder_Six.mp3"),
        track("Cylinder Seven", CYL, "Chris_Zabriskie_-_07_-_Cylinder_Seven.mp3"),
        track("Cylinder Eight", CYL, "Chris_Zabriskie_-_08_-_Cylinder_Eight.mp3"),
        track("Cylinder Nine", CYL, "Chris_Zabriskie_-_09_-_Cylinder_Nine.mp3"),
    ]),
    Album(id: "zabriskie-direct-to-video", title: "Direct to Video", artist: "Chris Zabriskie", description: "Cinematic synth, ambient piano",
          license: ZAB_CC, source: URL(string: "https://archive.org/details/ChrisZabriskieDirectToVideo")!, tracks: [
        track("Direct to Video", DTV, "Chris%20Zabriskie%20-%20Direct%20to%20Video%20-%2001%20Direct%20to%20Video.mp3"),
        track("What Does Anybody Know About Anything", DTV, "Chris%20Zabriskie%20-%20Direct%20to%20Video%20-%2002%20What%20Does%20Anybody%20Know%20About%20Anything.mp3"),
        track("I Don't See the Branches, I See the Leaves", DTV, "Chris%20Zabriskie%20-%20Direct%20to%20Video%20-%2003%20I%20Don%27t%20See%20the%20Branches%2C%20I%20See%20the%20Leaves.mp3"),
        track("I Want to Fall in Love on Snapchat", DTV, "Chris%20Zabriskie%20-%20Direct%20to%20Video%20-%2004%20I%20Want%20to%20Fall%20in%20Love%20on%20Snapchat.mp3"),
        track("But Enough About Me, Bill Paxton", DTV, "Chris%20Zabriskie%20-%20Direct%20to%20Video%20-%2005%20But%20Enough%20About%20Me%2C%20Bill%20Paxton.mp3"),
        track("God Be With You Till We Meet Again", DTV, "Chris%20Zabriskie%20-%20Direct%20to%20Video%20-%2006%20God%20Be%20With%20You%20Till%20We%20Meet%20Again.mp3"),
        track("It's Always Too Late to Start Over", DTV, "Chris%20Zabriskie%20-%20Direct%20to%20Video%20-%2007%20It%27s%20Always%20Too%20Late%20to%20Start%20Over.mp3"),
    ]),
    Album(id: "rosevere-mfp1", title: "Music For Podcasts", artist: "Lee Rosevere", description: "Chill electronic, light beats",
          license: LEE_CC, source: URL(string: "https://archive.org/details/LeeRosevere_MusicForPodcasts")!, tracks: [
        track("Let's Start at the Beginning", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2001%20Let%27s%20Start%20at%20the%20Beginning.mp3"),
        track("Late Night Tales", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2002%20Late%20Night%20Tales.mp3"),
        track("Curiousity", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2003%20Curiousity.mp3"),
        track("Looking Back", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2004%20Looking%20Back.mp3"),
        track("Tech Toys", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2005%20Tech%20Toys.mp3"),
        track("Quizitive", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2006%20Quizitive.mp3"),
        track("Universe Calling", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2007%20Universe%20Calling.mp3"),
        track("Max Flashback", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2008%20Max%20Flashback.mp3"),
        track("Biking in the Park", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2009%20Biking%20in%20the%20Park.mp3"),
        track("Musical Mathematics", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2010%20Musical%20Mathematics.mp3"),
        track("Glass Android", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2011%20Glass%20Android.mp3"),
        track("Content", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2012%20Content.mp3"),
        track("Credit Roll", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2013%20Credit%20Roll.mp3"),
        track("Going Home", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2014%20Going%20Home.mp3"),
        track("Featherlight", MFP1, "Lee%20Rosevere%20-%20Music%20For%20Podcasts%20-%2015%20Featherlight.mp3"),
    ]),
    Album(id: "rosevere-mfp2", title: "Music For Podcasts 2", artist: "Lee Rosevere", description: "Mellow electronic, ambient grooves",
          license: LEE_CC, source: URL(string: "https://archive.org/details/MusicForPodcasts02")!, tracks: [
        track("Places Unseen", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2001%20Places%20Unseen.mp3"),
        track("In A Moment", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2002%20In%20A%20Moment.mp3"),
        track("Heat Haze", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2003%20Heat%20Haze.mp3"),
        track("Gone", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2004%20Gone.mp3"),
        track("Under Suspicion", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2005%20Under%20Suspicion.mp3"),
        track("Keep Trying", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2006%20Keep%20Trying.mp3"),
        track("Evening Glow", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2007%20Evening%20Glow.mp3"),
        track("It's A Mystery", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2008%20It%27s%20A%20Mystery.mp3"),
        track("Thoughtful", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2009%20Thoughtful.mp3"),
        track("Puzzle Pieces", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2010%20Puzzle%20Pieces.mp3"),
        track("Reflections", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2011%20Reflections.mp3"),
        track("The Long Journey", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2012%20The%20Long%20Journey.mp3"),
        track("Wandering", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2013%20Wandering.mp3"),
        track("Try Anything Once", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2014%20Try%20Anything%20Once.mp3"),
        track("Snakes", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2015%20Snakes.mp3"),
        track("Last Call", MFP2, "Lee%20Rosevere%20-%20Music%20for%20Podcasts%202%20-%2016%20Last%20Call.mp3"),
    ]),
]
