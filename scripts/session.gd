class_name Session
extends RefCounted
## Carries choices between screens (which decks were picked). Static, so no autoload is needed.

static var decks: Array = [[], []]
static var deck_names: Array = ["", ""]
static var ai: Array = [false, true]
static var ai_delay := 0.8
static var tutorial := false      # main.gd runs the scripted tutorial instead of a normal game

## Online play (see Net): this computer's seat (0 = Player 1, white; 1 = Player 2, black),
## who goes first, and how many cards the opponent's deck has.
static var online := false
static var seat := 0
static var first := 0
static var opp_deck_size := 30

## Neon accents players can pick (the only colours in the game).
const ACCENTS := [["Cyan", Color("00f0ff")], ["Magenta", Color("ff2bd6")], ["Lime", Color("a6ff00")],
	["Orange", Color("ff7a00")], ["Yellow", Color("fff200")], ["Red", Color("ff2b4e")],
	["Violet", Color("9d4dff")], ["Mint", Color("00ff9c")]]
static var accents: Array = [0, 1]   # index into ACCENTS for player 1 (white) and player 2 (black)

static func accent(player: int) -> Color:
	return ACCENTS[accents[player]][1]
