C_Texture = C_Texture or {};
local CONST_ATLAS_WIDTH			= 1;
local CONST_ATLAS_HEIGHT		= 2;
local CONST_ATLAS_LEFT			= 3;
local CONST_ATLAS_RIGHT			= 4;
local CONST_ATLAS_TOP			= 5;
local CONST_ATLAS_BOTTOM		= 6;
local CONST_ATLAS_TILESHORIZ	= 7;
local CONST_ATLAS_TILESVERT		= 8;
local CONST_ATLAS_TEXTUREPATH	= 9;

-- HoT: the client has a native C_Texture.GetAtlasInfo for its own atlases; never replace it.
-- This addon looks up its own atlases (Atlas.lua) through CompactRaidFrame_GetAtlasInfo instead.
local nativeGetAtlasInfo = C_Texture.GetAtlasInfo;

local function AddonGetAtlasInfo( atlas )
    assert(atlas, "C_Texture.GetAtlasInfo: AtlasName must be specified");
    if ( nativeGetAtlasInfo and not ATLAS_INFO_STORAGE[atlas] ) then
        return nativeGetAtlasInfo(atlas);
    end
    assert(ATLAS_INFO_STORAGE[atlas], "C_Texture.GetAtlasInfo: Atlas named "..atlas.." does not exist");
    local info = ATLAS_INFO_STORAGE[atlas];
    return {
        width 				= info[CONST_ATLAS_WIDTH],
        height 				= info[CONST_ATLAS_HEIGHT],
        leftTexCoord 		= info[CONST_ATLAS_LEFT],
        rightTexCoord 		= info[CONST_ATLAS_RIGHT],
        topTexCoord 		= info[CONST_ATLAS_TOP],
        bottomTexCoord 		= info[CONST_ATLAS_BOTTOM],
        tilesHorizontally 	= info[CONST_ATLAS_TILESHORIZ],
        tilesVertically 	= info[CONST_ATLAS_TILESVERT],
        filename 			= info[CONST_ATLAS_TEXTUREPATH],
    };
end

CompactRaidFrame_GetAtlasInfo = AddonGetAtlasInfo;
if ( not nativeGetAtlasInfo ) then
    C_Texture.GetAtlasInfo = AddonGetAtlasInfo;
end
