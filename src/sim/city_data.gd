class_name CityData
## The city, compressed: the Beach with its three old avenues, Flamingo and Alton Road behind them, a causeway over the
## bay, and the mainland: Downtown, Overtown, the river, Brickell and Little Havana. Places are real, every business is invented.

## x: centre line, w: kerb to kerb, z0..z1: how far it runs.
const AVENUES := [{"name": "Washington Ave", "x": -130.0, "w": 14.0, "lanes": 2, "speed": 13.4, "z0": -26.0, "z1": 356.0}, {"name": "Collins Ave", "x": -20.0, "w": 12.0, "lanes": 1, "speed": 13.4, "z0": -26.0, "z1": 356.0},
	{"name": "Ocean Drive", "x": 80.0, "w": 10.0, "lanes": 1, "speed": 9.0, "z0": -26.0, "z1": 356.0}, {"name": "Euclid Ave", "x": -236.0, "w": 10.0, "lanes": 1, "speed": 9.0, "z0": -26.0, "z1": 356.0},
	{"name": "Alton Road", "x": -342.0, "w": 14.0, "lanes": 2, "speed": 13.4, "z0": -26.0, "z1": 356.0}, {"name": "Biscayne Blvd", "x": -690.0, "w": 14.0, "lanes": 2, "speed": 13.4, "z0": -142.0, "z1": 462.0},
	{"name": "Miami Ave", "x": -800.0, "w": 12.0, "lanes": 1, "speed": 11.0, "z0": -142.0, "z1": 462.0}, {"name": "7th Ave", "x": -935.0, "w": 12.0, "lanes": 1, "speed": 13.4, "z0": -142.0, "z1": 462.0}, {"name": "12th Ave", "x": -1050.0, "w": 11.0, "lanes": 1, "speed": 11.0, "z0": -142.0, "z1": 462.0}]
const STREETS := [{"name": "12th Street", "z": 0.0, "x0": -342.0, "x1": 80.0}, {"name": "11th Street", "z": 110.0, "x0": -342.0, "x1": 80.0}, {"name": "10th Street", "z": 220.0, "x0": -342.0, "x1": 80.0}, {"name": "9th Street", "z": 330.0, "x0": -342.0, "x1": 80.0},
	{"name": "the Causeway", "z": 110.0, "x0": -690.0, "x1": -342.0, "bridge": true}, {"name": "NW 8th Street", "z": -110.0, "x0": -1092.0, "x1": -690.0}, {"name": "NW 5th Street", "z": 0.0, "x0": -1092.0, "x1": -690.0}, {"name": "Flagler Street", "z": 110.0, "x0": -1092.0, "x1": -690.0},
	{"name": "River Drive", "z": 220.0, "x0": -1092.0, "x1": -690.0}, {"name": "Calle Ocho", "z": 330.0, "x0": -1092.0, "x1": -690.0}, {"name": "SW 11th Street", "z": 430.0, "x0": -1092.0, "x1": -690.0}]
## Service lanes behind the buildings: x, and the streets they run between.
const ALLEYS := [{"x": -76.25, "z0": 0.0, "z1": 330.0}, {"x": 30.5, "z0": 0.0, "z1": 330.0}, {"x": -183.5, "z0": 0.0, "z1": 330.0}, {"x": -291.0, "z0": 0.0, "z1": 330.0}, {"x": -745.0, "z0": -110.0, "z1": 220.0}, {"x": -990.0, "z0": -110.0, "z1": 220.0}]
## Water: rectangles of x, z, width, depth. Roads cross them on bridges.
const WATER := [Rect2(-640, -160, 244, 640), Rect2(-1112, 241, 472, 40)]
const LAND := [Rect2(-396, -26, 560, 382), Rect2(-1092, -142, 452, 604)]
const RAIL_X := -868.0       ## the elevated highway that was put through Overtown
const RIVER := Vector2(241.0, 281.0)
const SHORE_E := -396.0      ## the Beach's bay side
const SHORE_W := -640.0      ## the mainland's

## [area, x0, x1, z0, z1]
const AREAS := [["South Beach", -182.0, 200.0, -60.0, 400.0], ["Flamingo", -292.0, -182.0, -60.0, 400.0], ["Alton Road", -396.0, -292.0, -60.0, 400.0], ["the Causeway", -640.0, -396.0, -200.0, 500.0], ["the River", -1120.0, -640.0, 206.0, 288.0],
	["Overtown", -1120.0, -858.0, -160.0, 100.0], ["Downtown", -858.0, -640.0, -160.0, 206.0], ["Little Havana", -1120.0, -858.0, 100.0, 480.0], ["Brickell", -858.0, -640.0, 288.0, 480.0]]

## name, kind, floors, facade tint, neon tint, how it is built (homes).
const LOTS := {
	"ocean": [["Hotel Marlowe", "hotel", 3, "e9c7b0", "ff4f8b"], ["The Coralina", "hotel", 3, "cfe0d2", "4fe0ff"], ["Cafe Bahia", "cafe", 2, "e8dfc4", "ffb347"], ["Hotel Pelican Bay", "hotel", 3, "d6cfe6", "b57bff"],
		["The Windmere", "hotel", 4, "efe0b8", "ff5a4f"], ["Tides End Bar", "bar", 2, "bfd3dc", "4fa8ff"], ["Hotel Leonora", "hotel", 3, "f0cfc4", "ff7ab8"], ["Seawall Apartments", "apts", 3, "dcd8c2", "ffd27a", "walkup"],
		["The Adair", "hotel", 3, "cfe3e0", "5affc8"], ["Hotel Santander", "hotel", 4, "ead2b2", "ff9d4f"], ["Breakwater Cafe", "cafe", 2, "e6e2d6", "ff5f7a"], ["Beach House Apartments", "apts", 3, "d8c4c0", "ffd27a", "court"]],
	"collins_e": [["Night Owl Mart", "mart", 1, "c9c2b0", "ff6a3c"], ["Collins Coin Laundry", "laundry", 1, "c4d0d4", "7ad7ff"], ["Seabreeze Apartments", "apts", 3, "d9c7a4", "ffd27a", "walkup"], ["Rialto Records", "records", 2, "c9b6c8", "c77bff"],
		["Collins Pharmacy", "pharmacy", 2, "d8d8cc", "6affa0"], ["La Estrella Diner", "diner", 1, "e0d2c8", "ff4f5e"], ["Palmetto Apartments", "apts", 3, "bfcdbd", "ffd27a", "gallery"], ["Gulfstream Hardware", "hardware", 1, "c8b89a", "ffb347"],
		["Hotel Bonaventure", "hotel", 3, "e6cdb6", "ff8a5a"], ["Sunset Barber Shop", "barber", 1, "d0d4d8", "ff4f4f"], ["Second Tide Thrift", "thrift", 2, "cdbfa8", "8affd0"], ["Coral Court Apartments", "apts", 3, "e2c3ae", "ffd27a", "court"]],
	"collins_w": [["Mirador Apartments", "apts", 3, "cdd6c4", "ffd27a", "walkup"], ["The Low Room", "bar", 1, "8c7f86", "ff3f6a"], ["Flamingo Apartments", "apts", 2, "e4bdb4", "ffd27a", "court"], ["Biscayne Travel", "office", 2, "ccd0cc", "7ad7ff"],
		["Tropicana Apartments", "apts", 3, "d6cfa8", "ffd27a", "gallery"], ["Rosario's Market", "mart", 1, "d9b896", "ffcf4f"], ["Bayshore Clinic", "clinic", 2, "d4dcdc", "5aa8ff"], ["Everglade Apartments", "apts", 3, "b9c6b4", "ffd27a", "walkup"],
		["Club Paradiso", "club", 2, "6f6478", "ff3fd0"], ["Sandpiper Apartments", "apts", 2, "e0d6c0", "ffd27a", "rooming"], ["Del Mar Office", "office", 2, "c6c4bc", "ffffff"], ["Oleander Apartments", "apts", 3, "ddb8b0", "ffd27a", "court"]],
	"wash_e": [["Beach Police", "police", 2, "c8c4b4", "6aa0ff"], ["Lucky's Pawn", "pawn", 1, "b8a68c", "ffd23f"], ["Washington Arms", "apts", 3, "cbbca6", "ffd27a", "rooming"], ["Cafe Matanzas", "cafe", 1, "e0c39c", "ff6a3c"],
		["Star Apartments", "apts", 3, "c4c8b4", "ffd27a", "walkup"], ["Plaza Pharmacy", "pharmacy", 1, "d8d4cc", "6affa0"], ["Royal Palm Apartments", "apts", 3, "d8c0a4", "ffd27a", "court"], ["Washington Hardware", "hardware", 1, "bfae98", "ffb347"],
		["El Faro Bar", "bar", 1, "9a8878", "ffb03f"], ["Atlantic Apartments", "apts", 3, "bccad0", "ffd27a", "gallery"], ["Rag Picker Thrift", "thrift", 1, "c8b4a8", "ff9ad0"], ["Alton Labor Hall", "office", 1, "b4ac9c", "ffffff"]],
	"wash_w": [["Jefferson Apartments", "apts", 3, "cfc4ac", "ffd27a", "walkup"], ["Meridian Apartments", "apts", 2, "c0ccc0", "ffd27a", "court"], ["Lincoln Diner", "diner", 1, "d6c8bc", "ff5a4f"], ["Euclid Apartments", "apts", 3, "d8b8a8", "ffd27a", "walkup"],
		["Pennsylvania Apartments", "apts", 3, "c4c0b0", "ffd27a", "court"], ["Drexel Laundry", "laundry", 1, "c8d0cc", "7ad7ff"], ["Lenox Apartments", "apts", 3, "ddd0a8", "ffd27a", "gallery"], ["Beach Storage", "office", 1, "a8a49c", "ffcf4f"],
		["Michigan Apartments", "apts", 2, "c8b8b8", "ffd27a", "rooming"], ["Alton Apartments", "apts", 3, "b8c4b0", "ffd27a", "walkup"], ["Kings Barber", "barber", 1, "ccc8c0", "ff4f4f"], ["West Avenue Apartments", "apts", 3, "d4bca0", "ffd27a", "gallery"]],
}

## One side of a road. side: +1 is east or south of it. A lot with no name is called by its address.
## H: home styles, given only by name; the builder picks colours and floors.
const STRIPS := [
	{"on": "Euclid Ave", "side": 1, "a": 8.0, "b": 102.0, "lots": ["spanish", "bungalow", "court", "bungalow", "spanish"]}, {"on": "Euclid Ave", "side": 1, "a": 118.0, "b": 212.0, "lots": ["bungalow", "bungalow", "walkup", "spanish", "bungalow"]},
	{"on": "Euclid Ave", "side": 1, "a": 228.0, "b": 322.0, "lots": ["court", "bungalow", ["St. Brendan's", "church", 1, "e6dcc6", "ffffff", "", 17.0], "bungalow", "bungalow"]},
	{"on": "Euclid Ave", "side": -1, "a": 8.0, "b": 102.0, "lots": ["bungalow", "walkup", "bungalow", "spanish", "bungalow"]}, {"on": "Euclid Ave", "side": -1, "a": 118.0, "b": 212.0, "lots": ["spanish", "bungalow", "bungalow", "bungalow", "block", "bungalow"]},
	{"on": "Euclid Ave", "side": -1, "a": 228.0, "b": 322.0, "lots": ["bungalow", "court", "spanish", "bungalow", "bungalow"]},
	{"on": "Alton Road", "side": 1, "a": 8.0, "b": 102.0, "lots": [["Alton Service", "gas", 1, "d8d4c8", "ff5a3c", "", 26.0], ["Bay Liquors", "mart", 1, "c4b89c", "ffcf4f", "", 15.0], ["Alton Cafeteria", "cafe", 1, "d8c09c", "ff8a4f", "", 15.0], ["Tico's Body Shop", "garage", 1, "a8a49a", "7ad7ff", "", 22.0]]},
	{"on": "Alton Road", "side": 1, "a": 118.0, "b": 212.0, "lots": [["Bayside Hardware", "hardware", 1, "bfae98", "ffb347", "", 15.0], ["The Anchorage", "bar", 1, "7c7468", "4fa8ff", "", 14.0], ["Alton Coin Wash", "laundry", 1, "c4d0d4", "7ad7ff", "", 13.0], "gallery"]},
	{"on": "Alton Road", "side": 1, "a": 228.0, "b": 322.0, "lots": ["duplex", "duplex", ["Fifth Street Gym", "gym", 1, "b8aa94", "ff6a3c", "", 18.0], ["West Side Market", "mart", 1, "d4c4a4", "ffcf4f", "", 15.0], "block"]},
	{"on": "Alton Road", "side": -1, "a": 8.0, "b": 98.0, "lots": [["Bay Harbor Tower", "apts", 13, "ded8cc", "ffd27a", "tower"], ["Biscayne Bay Towers", "apts", 16, "e4dcc8", "ffd27a", "tower"]]}, {"on": "Alton Road", "side": -1, "a": 122.0, "b": 212.0, "lots": [["Yacht Basin", "office", 1, "d4dcdc", "7ad7ff", "", 18.0], ["Sunset Tower", "apts", 11, "d8c8b4", "ffd27a", "tower"]]},
	{"on": "Alton Road", "side": -1, "a": 228.0, "b": 322.0, "lots": [["South Bay Club", "apts", 14, "d6d2c6", "ffd27a", "tower"], ["Bay Breeze Motel", "apts", 2, "cfe0dc", "4fe0ff", "motel"]]},

	{"on": "Biscayne Blvd", "side": -1, "a": -102.0, "b": -8.0, "lots": [["Sirocco Motel", "apts", 2, "e6d2b0", "ff5a8a", "motel"], ["Boulevard Grill", "diner", 1, "d8c8bc", "ff4f5e", "", 17.0], ["Caravan Court", "apts", 2, "c8dcd8", "ffb03f", "motel"]]},
	{"on": "Biscayne Blvd", "side": -1, "a": 8.0, "b": 102.0, "lots": [["Hotel Dade", "hotel", 9, "d8cab0", "ff9d4f", "", 24.0], ["Southeast Trust", "bank", 12, "c8ccd0", "ffffff", "", 22.0], ["Flagship Arcade", "office", 7, "ccc4b4", "ffffff", "", 20.0], ["Bayfront Cafeteria", "cafe", 2, "dcc8a8", "ffb347", "", 16.0]]},
	{"on": "Biscayne Blvd", "side": -1, "a": 118.0, "b": 212.0, "lots": [["One Bayfront Center", "office", 18, "9fb0b8", "ffffff", "", 28.0], ["Hotel Granada", "hotel", 7, "d4bca0", "ff5a4f", "", 22.0], ["Bus Depot", "depot", 1, "c4c0b0", "4fa8ff", "", 28.0]]},
	{"on": "Miami Ave", "side": 1, "a": 8.0, "b": 102.0, "lots": [["Miami City Police", "police", 5, "c4c2b8", "6aa0ff", "", 26.0], ["Royal Jewelry Exchange", "pawn", 3, "b8ac98", "ffd23f", "", 15.0], ["Mode de Paris", "thrift", 3, "d0bcae", "ff9ad0", "", 15.0], ["Avenue Electronics", "electronics", 2, "a8a4a8", "7ad7ff", "", 15.0], ["Metro Drugs", "pharmacy", 2, "d4d4c8", "6affa0", "", 14.0]]},
	{"on": "Miami Ave", "side": 1, "a": 118.0, "b": 212.0, "lots": [["Acropolis Lunch", "diner", 2, "d2c0b0", "ff8a4f", "", 15.0], ["Garment Lofts", "warehouse", 5, "a89484", "ffffff", "", 24.0], ["The River House", "bar", 2, "8a7460", "ff6a3c", "", 14.0], ["Gulf Shoe Repair", "barber", 1, "bcb0a0", "ffd27a", "", 11.0], ["River Rooms", "apts", 3, "b8a894", "ffd27a", "rooming"]]},
	{"on": "Miami Ave", "side": 1, "a": -102.0, "b": -8.0, "lots": [["Park West Storage", "warehouse", 3, "a4988c", "ffffff", "", 26.0], ["Club Meridian", "club", 2, "5c5468", "b57bff", "", 19.0], "rooming", ["Ninth Street Paint", "garage", 1, "a8a090", "ffb347", "", 22.0]]},
	{"on": "Miami Ave", "side": -1, "a": 8.0, "b": 102.0, "lots": [["Dade Dress Company", "thrift", 4, "ccb8a4", "ff7ab8", "", 16.0], ["Capitol Building", "office", 8, "c0b8a8", "ffffff", "", 22.0], ["Flagler Records", "records", 2, "b0a4b4", "c77bff", "", 14.0], ["Mercado Central", "mart", 2, "d4b890", "ffcf4f", "", 15.0], ["Arcade Barber", "barber", 1, "ccd0d0", "ff4f4f", "", 11.0]]},
	{"on": "Miami Ave", "side": -1, "a": 118.0, "b": 212.0, "lots": [["Hotel Covington", "hotel", 6, "ccb498", "ffb03f", "", 20.0], ["Bond and Bail", "office", 2, "b8b4a4", "ffd23f", "", 14.0], ["County Clinic", "clinic", 3, "d0d8d8", "5aa8ff", "", 20.0], ["Marine Supply", "hardware", 2, "b0aca0", "7ad7ff", "", 15.0]]},
	{"on": "Miami Ave", "side": -1, "a": -102.0, "b": -8.0, "lots": [["Atlantic Cold Storage", "warehouse", 2, "b4b0a4", "ffffff", "", 30.0], ["The Blue Heron Room", "club", 2, "74545c", "ff3f6a", "", 19.0], "rooming", "shotgun", "shotgun"]},

	{"on": "7th Ave", "side": 1, "a": -102.0, "b": -8.0, "lots": ["shotgun", "shotgun", "shotgun", ["Mount Hope Church", "church", 1, "e2dccc", "ffffff", "", 17.0], "shotgun", "shotgun", "rooming"]}, {"on": "7th Ave", "side": 1, "a": 8.0, "b": 102.0, "lots": ["rows", ["Shorty's Grocery", "mart", 1, "c8b494", "ffcf4f", "", 14.0], "rooming", "shotgun", "shotgun"]},
	{"on": "7th Ave", "side": -1, "a": -102.0, "b": -8.0, "lots": ["rows", "rows", "shotgun", "shotgun"]}, {"on": "7th Ave", "side": -1, "a": 8.0, "b": 102.0, "lots": [["Two Sisters Kitchen", "diner", 1, "d8c0a0", "ff8a4f", "", 15.0], ["Clean Cut Barber", "barber", 1, "c8c4b8", "ff4f4f", "", 11.0], ["Rockland Lounge", "bar", 1, "6c5c58", "ff5a4f", "", 14.0], "duplex", "shotgun", "gallery"]},
	{"on": "12th Ave", "side": 1, "a": -102.0, "b": -8.0, "lots": ["duplex", "block", "shotgun", "shotgun", "shotgun", "duplex"]}, {"on": "12th Ave", "side": 1, "a": 8.0, "b": 102.0, "lots": ["block", ["Coin-O-Matic", "laundry", 1, "c0ccd0", "7ad7ff", "", 13.0], "duplex", "duplex", "block"]},
	{"on": "12th Ave", "side": -1, "a": -102.0, "b": -8.0, "depth": 26.0, "lots": ["block", "block", "duplex", "block", "duplex"]}, {"on": "12th Ave", "side": -1, "a": 8.0, "b": 102.0, "depth": 26.0, "lots": ["duplex", "block", "gallery", "block"]},

	{"on": "7th Ave", "side": 1, "a": 118.0, "b": 208.0, "lots": [["Miramar Fish House", "warehouse", 1, "b4bcb8", "7ad7ff", "", 26.0], "duplex", ["River Diesel", "garage", 1, "a49c8c", "ffb347", "", 22.0], "block"]}, {"on": "7th Ave", "side": -1, "a": 118.0, "b": 208.0, "lots": ["block", "bungalow", "bungalow", ["The Grandstand", "bar", 1, "8c6c54", "ff9d4f", "", 14.0], "duplex"]},
	{"on": "12th Ave", "side": 1, "a": 118.0, "b": 208.0, "lots": ["bungalow", "bungalow", "court", "bungalow"]}, {"on": "12th Ave", "side": -1, "a": 118.0, "b": 208.0, "depth": 26.0, "lots": ["block", "block", "spanish", "duplex", "bungalow"]},

	{"on": "Calle Ocho", "side": -1, "a": -1042.0, "b": -944.0, "lots": [["Panaderia Oriente", "cafe", 1, "e4c89c", "ffb03f", "", 15.0], ["Farmacia Luz", "pharmacy", 1, "d8d8c8", "6affa0", "", 14.0], ["Libreria Marti", "books", 1, "c4a888", "ffd27a", "", 13.0], ["Botanica San Lazaro", "books", 1, "b4c0a4", "c77bff", "", 12.0], ["Ferreteria El Clavo", "hardware", 1, "c4ac90", "ffb347", "", 14.0], ["Casa Ybor Cigars", "thrift", 1, "a8784c", "ff6a3c", "", 13.0]]},
	{"on": "Calle Ocho", "side": 1, "a": -1042.0, "b": -944.0, "lots": [["Restaurante Varadero", "diner", 1, "e0c4a4", "ff4f5e", "", 16.0], ["Discos Habana", "records", 1, "c8a4a0", "ff7ab8", "", 13.0], ["Supermercado La Union", "mart", 1, "dcc494", "ffcf4f", "", 16.0], ["Teatro Tropical", "club", 2, "b46c58", "ff3f6a", "", 20.0], ["Barberia Siboney", "barber", 1, "d0d0c4", "ff4f4f", "", 11.0], ["Lavanderia Ocho", "laundry", 1, "c0d0d0", "7ad7ff", "", 12.0]]},
	{"on": "Calle Ocho", "side": -1, "a": -926.0, "b": -880.0, "lots": [["El Pescador", "diner", 1, "c8d4d0", "4fa8ff", "", 15.0], ["Iglesia San Juan", "church", 1, "ece0c8", "ffffff", "", 17.0]]}, {"on": "Calle Ocho", "side": 1, "a": -926.0, "b": -880.0, "lots": [["Cafe Ocho", "cafe", 1, "d8b080", "ff8a4f", "", 14.0], ["Union Hall 1267", "office", 1, "bcb4a0", "ffffff", "", 16.0]]},
	{"on": "SW 11th Street", "side": -1, "a": -1042.0, "b": -944.0, "depth": 34.0, "lots": ["bungalow", "bungalow", "spanish", "bungalow", "block", "bungalow"]}, {"on": "SW 11th Street", "side": 1, "a": -1042.0, "b": -944.0, "depth": 26.0, "lots": ["block", "bungalow", "bungalow", "duplex", "bungalow", "block"]},
	{"on": "SW 11th Street", "side": -1, "a": -926.0, "b": -880.0, "depth": 34.0, "lots": ["court", "bungalow"]}, {"on": "SW 11th Street", "side": 1, "a": -926.0, "b": -880.0, "depth": 26.0, "lots": ["duplex", "bungalow"]},

	{"on": "Biscayne Blvd", "side": -1, "a": 292.0, "b": 322.0, "lots": [["Banco del Istmo", "bank", 15, "a8b4b8", "ffffff", "", 26.0]]}, {"on": "Biscayne Blvd", "side": -1, "a": 338.0, "b": 422.0, "lots": [["Brickell Arms", "apts", 12, "e0d4c4", "ffd27a", "tower"], ["Meridiana House", "apts", 17, "d4dce0", "ff5a4f", "tower"]]},
	{"on": "Biscayne Blvd", "side": 1, "a": 340.0, "b": 422.0, "lots": [["Villa Marisol", "apts", 18, "e8d0c4", "ffd27a", "tower"], ["Bayshore House", "apts", 15, "dcd8cc", "ffd27a", "tower"]]},
	{"on": "Miami Ave", "side": 1, "a": 292.0, "b": 322.0, "lots": [["South Bridge Motel", "apts", 2, "d8ccb0", "ff9d4f", "motel", 30.0]]}, {"on": "Miami Ave", "side": 1, "a": 338.0, "b": 422.0, "lots": ["spanish", "gallery", "spanish", "bungalow"]}, {"on": "Miami Ave", "side": -1, "a": 292.0, "b": 322.0, "lots": [["Brickell Food Store", "mart", 1, "d0c4a8", "ffcf4f", "", 15.0], ["Dry Dock Bar", "bar", 1, "7c746c", "4fa8ff", "", 13.0]]},
	{"on": "Miami Ave", "side": -1, "a": 338.0, "b": 422.0, "lots": ["bungalow", "court", "bungalow", "spanish"]},
]
