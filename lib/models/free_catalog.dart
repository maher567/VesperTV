// SPDX-License-Identifier: GPL-3.0-only
// Internet Archive items marked public domain by their contributors.
// Keep exact source filenames. Stream only the item selected by the viewer.
class ArchiveVideo {
  const ArchiveVideo(this.item, this.file, this.label);
  final String item, file, label;
  String get url => Uri(
    scheme: 'https',
    host: 'archive.org',
    pathSegments: ['download', item, file],
  ).toString();
  String get cover => 'https://archive.org/services/img/$item';
}

class FreeTitle {
  const FreeTitle(this.ar, this.en, this.year, this.videos);
  final String ar, en;
  final int year;
  final List<ArchiveVideo> videos;
  String name(bool arabic) => arabic ? ar : en;
}

const freeMovies = [
  FreeTitle("الجنرال", "The General", 1926, [
    ArchiveVideo("TheGeneral", "The_General_512kb.mp4", "The General"),
  ]),
  FreeTitle("العالم المفقود", "The Lost World", 1925, [
    ArchiveVideo(
      "TheLostWorld1925",
      "TheLostWorld1925_256.mp4",
      "The Lost World",
    ),
  ]),
  FreeTitle("فتاته يوم الجمعة", "His Girl Friday", 1940, [
    ArchiveVideo(
      "HisGirlFriday",
      "MoviePowderPresentsHisGirlFriday_512kb.mp4",
      "His Girl Friday",
    ),
  ]),
  FreeTitle("ستيمبوت بيل جونيور", "Steamboat Bill, Jr.", 1928, [
    ArchiveVideo(
      "SteamboatBillJr",
      "Steamboat_Bill.Jr_512kb.mp4",
      "Steamboat Bill, Jr.",
    ),
  ]),
  FreeTitle("الغريب", "The Stranger", 1946, [
    ArchiveVideo("TheStranger_0", "The_Stranger_512kb.mp4", "The Stranger"),
  ]),
  FreeTitle("البيت الأحمر", "The Red House", 1947, [
    ArchiveVideo("TheRedHouse", "The_Red_House_512kb.mp4", "The Red House"),
  ]),
];
const freeSeries = [
  FreeTitle("شرلوك هولمز", "Sherlock Holmes", 1954, [
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 01 The Case of the Cunningham Heritage.mp4",
      "The Case of the Cunningham Heritage",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 02 The Case Of Lady Beryl.mp4",
      "The Case Of Lady Beryl",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 03 The Case of the Pennsylvania Gun.mp4",
      "The Case of the Pennsylvania Gun",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 04 The Case Of The Texas Cowgirl.mp4",
      "The Case Of The Texas Cowgirl",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 05 The Case Of The Belligerent Ghost.mp4",
      "The Case Of The Belligerent Ghost",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 06 The Case Of The Shy Ballerina.mp4",
      "The Case Of The Shy Ballerina",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 07 The Case Of The Winthrop Legend.mp4",
      "The Case Of The Winthrop Legend",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 08 The Case Of The Blind Man's Bluff.mp4",
      "The Case Of The Blind Man's Bluff",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 09 The Case Of Harry Crocker.mp4",
      "The Case Of Harry Crocker",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 10 Mother Hubbard.mp4",
      "Mother Hubbard",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 11 Red Headed League.mp4",
      "Red Headed League",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 12 Shoeless Engineer.mp4",
      "Shoeless Engineer",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 13 Split Ticket.mp4",
      "Split Ticket",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 14 French Interpreter.mp4",
      "French Interpreter",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 15 Singing Violin.mp4",
      "Singing Violin",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 16 The Case Of The Greystone Insription.mp4",
      "The Case Of The Greystone Insription",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 17 The Case Of The Laughing Mummy.mp4",
      "The Case Of The Laughing Mummy",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 18 The Case Of The Thistle Killer.mp4",
      "The Case Of The Thistle Killer",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 19 The Case Of The Vanished Detective.mp4",
      "The Case Of The Vanished Detective",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 20 The Case Of The Careless Suffragette.mp4",
      "The Case Of The Careless Suffragette",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 21 The Case Of The Reluctant Carpenter.mp4",
      "The Case Of The Reluctant Carpenter",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 22 The Case Of The Deadly Prophecy.mp4",
      "The Case Of The Deadly Prophecy",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 23 The Case Of The Deadly Pudding.mp4",
      "The Case Of The Deadly Pudding",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 24 The Case Of The Night Train Riddle.mp4",
      "The Case Of The Night Train Riddle",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 25 The Case Of The Violent Suitor.mp4",
      "The Case Of The Violent Suitor",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 26 The Case Of The Baker Street Nursemaids.mp4",
      "The Case Of The Baker Street Nursemaids",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 27 The Case Of The Perfect Husband.mp4",
      "The Case Of The Perfect Husband",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 28 The Case Of The Jolly Hangman.mp4",
      "The Case Of The Jolly Hangman",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 29 The Case Of The Impostor Mystery.mp4",
      "The Case Of The Impostor Mystery",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 30 The Case Of The Eiffel Tower.mp4",
      "The Case Of The Eiffel Tower",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 31 The Case Of The Exhumed Client.mp4",
      "The Case Of The Exhumed Client",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 32 The Case Of The Impromptu Performance.mp4",
      "The Case Of The Impromptu Performance",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 33 The Case of the Baker Street Bachelors.mp4",
      "The Case of the Baker Street Bachelors",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 34 The Case of the Royal Murder.mp4",
      "The Case of the Royal Murder",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 35 The Case of the Haunted Gainsborough.mp4",
      "The Case of the Haunted Gainsborough",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 36 The Case of the Neurotic Detective.mp4",
      "The Case of the Neurotic Detective",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 37 The Case of the Unlucky Gambler.mp4",
      "The Case of the Unlucky Gambler",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 38 The Case of the Diamond Tooth.mp4",
      "The Case of the Diamond Tooth",
    ),
    ArchiveVideo(
      "SherlockHolmes1954",
      "Sherlock Holmes 39 The Case of the Tyrant's Daughter.mp4",
      "The Case of the Tyrant's Daughter",
    ),
  ]),
  FreeTitle("مغامرات روبن هود", "The Adventures of Robin Hood", 1955, [
    ArchiveVideo(
      "AdventuresOfRobinHoodEp1TheComingOfRobinHood",
      "Adventures of Robin Hood ( ep 1 the Coming of Robin Hood).mp4",
      "the Coming of Robin Hood",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep2TheMoneylender",
      "Adventures of Robin Hood (ep 2 the Moneylender).mp4",
      "the Moneylender",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep3DeadOrAlive",
      "Adventures of Robin Hood (ep 3 Dead or Alive).mp4",
      "Dead or Alive",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep4FriarTuck",
      "Adventures of Robin Hood (ep 4 Friar Tuck).mp4",
      "Friar Tuck",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep5MaidMarion",
      "Adventures of Robin Hood (ep 5 Maid Marion).mp4",
      "Maid Marion",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp6GuestForTheGallows",
      "Adventures of Robin Hood ep 6 Guest for the Gallows.mp4",
      "Guest for the Gallows",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp7TheChallenge",
      "Adventures of Robin Hood ep 7 the Challenge.mp4",
      "the Challenge",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp8QueenEleanor",
      "Adventures of Robin Hood ep 8 Queen Eleanor.mp4",
      "Queen Eleanor",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep9Checkmate",
      "Adventures of Robin Hood (ep 9 Checkmate).mp4",
      "Checkmate",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep10TheOrdeal",
      "Adventures of Robin Hood (ep 10 The Ordeal).mp4",
      "The Ordeal",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp11AHusbandForMarion",
      "Adventures of Robin Hood - ep 11 A Husband for Marion.mp4",
      "A Husband for Marion",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep12TheHighlander",
      "Adventures of Robin Hood (ep 12 The Highlander).mp4",
      "The Highlander",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHood9ep13TheYoungestOutlaw",
      "Adventures of Robin Hood 9ep 13 the Youngest Outlaw).mp4",
      "The Youngest Outlaw",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep14TheBetrothal",
      "Adventures of Robin Hood (ep 14 the Betrothal).mp4",
      "the Betrothal",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodeip15TheAlchemist",
      "Adventures of Robin Hood (eip 15 the Alchemist).mp4",
      "the Alchemist",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep16TheJongleur",
      "Adventures of Robin Hood (ep 16 The Jongleur ).mp4",
      "The Jongleur",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEP17TheBrothers",
      "Adventures of Robin Hood (EP 17 the Brothers).mp4",
      "the Brothers",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep18TheIntruders",
      "Adventures of Robin Hood (ep 18 The Intruders).mp4",
      "The Intruders",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep19TheSheriffsBoots",
      "Adventures of Robin Hood (ep 19 The Sheriff's Boots).mp4",
      "The Sheriff's Boots",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep20ErrandOfMercy",
      "Adventures of Robin Hood (ep 20 Errand of Mercy).mp4",
      "Errand of Mercy",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep21TheVandals",
      "Adventures of Robin Hood (ep 21 the Vandals).mp4",
      "the Vandals",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep22KingRichard",
      "Adventures of Robin Hood (ep 22 King Richard).mp4",
      "King Richard",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep23LadiesOfSherwood",
      "Adventures of Robin Hood (ep 23 Ladies of Sherwood).mp4",
      "Ladies of Sherwood",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep24WillScarlet",
      "Adventures of Robin Hood(ep 24 Will Scarlet).mp4",
      "Will Scarlet",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep25DesertedCastle",
      "Adventures of Robin Hood (ep 25 Deserted Castle ).ia.mp4",
      "Deserted Castle ).ia",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep26TheMiser",
      "Adventures of Robin Hood (ep 26 The Miser).ia.mp4",
      "The Miser).ia",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodTrialByBattleHQ",
      "Adventures of Robin Hood (Trial by Battle) HQ.mp4",
      "Trial by Battle",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp28ChildrenOfGreenwoodHQ",
      "Adventures of Robin Hood ( ep 28 Children of Greenwood) HQ.mp4",
      "Children of Greenwood",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep29TheMayQueenHQ",
      "Adventures of Robin Hood (ep 29 The May Queen) HQ.mp4",
      "The May Queen",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp30TheWandererHQ",
      "Adventures of Robin Hood ( ep 30 the Wanderer) HQ.mp4",
      "the Wanderer",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp31ByzantineTreasureHQ",
      "Adventures of Robin Hood ( ep 31 Byzantine Treasure) HQ.mp4",
      "Byzantine Treasure",
    ),
    ArchiveVideo(
      "32AdventuresOfRobinHoodEp32SecretMissionHQ",
      "32 Adventures of Robin Hood ( ep 32 Secret Mission) HQ.mp4",
      "Secret Mission",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp33TheInquisitorHQ",
      "Adventures of Robin Hood ( ep 33 The Inquisitor) HQ.mp4",
      "The Inquisitor",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodEp34TablesTurnedHQ",
      "Adventures of Robin Hood ( ep 34 Tables Turned) HQ.mp4",
      "Tables Turned",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep35TheTraitorHQ",
      "Adventures of Robin Hood (ep 35 The Traitor) HQ.mp4",
      "The Traitor",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodep36TheThorkilGhostHQ",
      "Adventures of Robin Hood (ep 36 The Thorkil Ghost) HQ.mp4",
      "The Thorkil Ghost",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodHQEp37TheKnightWhoCameToDinner",
      "Adventures of Robin Hood HQ ep 37 The Knight Who Came to Dinner.mp4",
      "The Knight Who Came to Dinner",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodHQEp38TheWager",
      "Adventures of Robin Hood HQ ep 38 The Wager.mp4",
      "The Wager",
    ),
    ArchiveVideo(
      "AdventuresOfRobinHoodHQEp39ThePrisoner",
      "Adventures of Robin Hood HQ ep 39 The Prisoner.mp4",
      "The Prisoner",
    ),
  ]),
];
