
{%REGION blob_sprite}

//======================================================================
//
//	blob_sprite, 32x128@4, 
//	+ palette 16 entries, not compressed
//	+ bitmap not compressed
//	Total size: 32 + 2048 = 2080
//
//	Time-stamp: 2026-11-29, 16:38:18
//	Exported by Cearn's GBA Image Transmogrifier, v0.9.2
//	( http://www.coranac.com/projects/#grit )
//
//======================================================================

{$IFNDEF GRIT_BLOB_SPRITE_INC}
{$DEFINE GRIT_BLOB_SPRITE_INC}

const blob_spriteBitmapLen = 2048;
      blob_spriteBitmapMax = 512;
var blob_spriteBitmap: array [0..511] of LongWord; cvar; external;

const blob_spritePalLen = 32;
      blob_spritePalMax = 16;
var blob_spritePal: array [0..15] of Word; cvar; external;

{$ENDIF GRIT_BLOB_SPRITE_INC}

{%ENDREGION blob_sprite}
