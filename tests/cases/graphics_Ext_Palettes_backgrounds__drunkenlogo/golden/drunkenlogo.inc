
{%REGION drunkenlogo}

//======================================================================
//
//	drunkenlogo, 256x192@8, 
//	+ palette 256 entries, not compressed
//	+ 547 tiles (t|f reduced) not compressed
//	+ regular map (flat), not compressed, 32x24 
//	Total size: 512 + 35008 + 1536 = 37056
//
//	Time-stamp: 2026-11-29, 16:38:20
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_DRUNKENLOGO_INC}
{$DEFINE GRIT_DRUNKENLOGO_INC}

const drunkenlogoTilesLen = 35008;
      drunkenlogoTilesMax = 8752;
var drunkenlogoTiles: array [0..8751] of LongWord; cvar; external;

const drunkenlogoMapLen = 1536;
      drunkenlogoMapMax = 768;
var drunkenlogoMap: array [0..767] of Word; cvar; external;

const drunkenlogoPalLen = 512;
      drunkenlogoPalMax = 256;
var drunkenlogoPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_DRUNKENLOGO_INC}

{%ENDREGION drunkenlogo}
