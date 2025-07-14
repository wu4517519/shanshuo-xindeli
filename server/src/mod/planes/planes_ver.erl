%%----------------------------------------------------
%% 位面改版版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(planes_ver).
-export([
    do/1
    ,do_load_partner_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("planes.hrl").

%%版本转换
do({m_planes, Ver = 1, Floor, FloorList, UpdateTime, PartnersHpRadio, Buffs, BuffsExt, SessionIds, LoadPartners, LoadPartnersNextId,
    DunPower, Formation, IsPass, RewardList}) ->
    IsSpar = ?false,
    do({m_planes, Ver + 1, Floor, FloorList, UpdateTime, PartnersHpRadio, Buffs, BuffsExt, SessionIds, LoadPartners, LoadPartnersNextId,
        DunPower, Formation, IsPass, RewardList, IsSpar});
do(Data = #m_planes{ver = ?M_PLANES_VER, floor_list = FloorList, load_partners = LoadPartners}) ->
    NewPlanesFloorList = [do_planes_floor_ver(PlanesFloor) || PlanesFloor <- FloorList],
    NewLoadPartners = [do_load_partner_ver(LoadPartner) || LoadPartner <- LoadPartners],
    {ok, Data#m_planes{floor_list = NewPlanesFloorList, load_partners = NewLoadPartners}};
do(Data) ->
    ?ERR("位面版本转换未知旧数据"),
    {ok, Data}.

%%位面层数版本转换
do_planes_floor_ver(PlanesFloor = #planes_floor{ver = ?PLANES_FLOOR_VER, tile_list = TileList}) ->
    NewTileList = [do_planes_tile_ver(SecretTile) || SecretTile <- TileList],
    PlanesFloor#planes_floor{tile_list = NewTileList};
do_planes_floor_ver(S) ->
    ?ERR("位面层数版本号转换错误"),
    S.

%%位面租借英雄版本转换
do_load_partner_ver(LoadPartner = #planes_load_partner{ver = ?PLANES_LOAD_PARTNER_VEER}) ->
    LoadPartner;
do_load_partner_ver(S) ->
    ?ERR("位面租借英雄版本号转换错误"),
    S.

%%位面格子版本转换
do_planes_tile_ver(PlanesTile = #planes_tile{ver = ?PLANES_TILE_VER}) ->
    PlanesTile;
do_planes_tile_ver(S) ->
    ?ERR("位面格子版本号转换错误"),
    S.