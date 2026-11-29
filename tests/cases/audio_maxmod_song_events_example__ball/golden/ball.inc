
{%REGION ball}

//======================================================================
//
//	ball, 32x32@8, 
//	+ palette 256 entries, not compressed
//	+ 16 tiles not compressed
//	Total size: 512 + 1024 = 1536
//
//	Time-stamp: 2026-11-29, 16:38:17
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_BALL_INC}
{$DEFINE GRIT_BALL_INC}

const ballTilesLen = 1024;
      ballTilesMax = 256;
var ballTiles: array [0..255] of LongWord; cvar; external;

const ballPalLen = 512;
      ballPalMax = 256;
var ballPal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_BALL_INC}

{%ENDREGION ball}
