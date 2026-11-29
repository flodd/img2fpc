
{%REGION test_sprite}

//======================================================================
//
//	test_sprite, 128x128@8, 
//	+ palette 256 entries, not compressed
//	+ bitmap not compressed
//	Total size: 512 + 16384 = 16896
//
//	Time-stamp: 2026-11-29, 16:38:19
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_TEST_SPRITE_INC}
{$DEFINE GRIT_TEST_SPRITE_INC}

const test_spriteBitmapLen = 16384;
      test_spriteBitmapMax = 4096;
var test_spriteBitmap: array [0..4095] of LongWord; cvar; external;

const test_spritePalLen = 512;
      test_spritePalMax = 256;
var test_spritePal: array [0..255] of Word; cvar; external;

{$ENDIF GRIT_TEST_SPRITE_INC}

{%ENDREGION test_sprite}
