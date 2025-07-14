%%----------------------------------------------------
%% 位面版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(secret_dun_ver).
-export([
    do/1
]).
-include("common.hrl").
-include("role.hrl").
-include("secret_dun.hrl").

%%版本转换
do({m_secret_dun, Ver = 1, DunId, DunFloor, Val, MaxVal, FloorList, DunIds, RewardDunIds, UpdateTime, PartnerHpRadio, Bag, BagNextId, Buffs, SessionIds, LoadPartners, LoadPartnersNextId}) ->
    DunPower = 0,
    do({m_secret_dun, Ver + 1, DunId, DunFloor, Val, MaxVal, FloorList, DunIds, RewardDunIds, UpdateTime, PartnerHpRadio, Bag, BagNextId, Buffs, SessionIds, LoadPartners, LoadPartnersNextId, DunPower});
do({m_secret_dun, Ver = 2, DunId, DunFloor, Val, MaxVal, FloorList, DunIds, RewardDunIds, UpdateTime, PartnerHpRadio, Bag, BagNextId, Buffs, SessionIds, LoadPartners, LoadPartnersNextId, DunPower}) ->
    Formation = {1, [], 0}  ,
    do({m_secret_dun, Ver + 1, DunId, DunFloor, Val, MaxVal, FloorList, DunIds, RewardDunIds, UpdateTime, PartnerHpRadio, Bag, BagNextId, Buffs, SessionIds, LoadPartners, LoadPartnersNextId, DunPower, Formation});
do(Data = #m_secret_dun{ver = ?M_SECRET_DUN_VER, floor_list = FloorList, load_partners = LoadPartners, bag = Bag}) ->
    NewSecretFloor = [do_secret_floor_ver(SecretFloor) || SecretFloor <- FloorList],
    NewLoadPartners = [do_load_partner_ver(LoadPartner) || LoadPartner <- LoadPartners],
    NewBag = [do_secret_item_ver(SecretItem) || SecretItem <- Bag],
    {ok, Data#m_secret_dun{floor_list = NewSecretFloor, load_partners = NewLoadPartners, bag = NewBag}};
do(Data) ->
    ?ERR("位面版本转换未知旧数据"),
    {ok, Data}.

%%位面层数版本转换
do_secret_floor_ver({secret_floor, Ver = 1, Floor, Index, MapId, TileList, WalkTile}) ->
    FightIds = [],
    do_secret_floor_ver({secret_floor, Ver + 1, Floor, Index, MapId, TileList, WalkTile, FightIds});
do_secret_floor_ver(SecretFloor = #secret_floor{ver = ?SECRET_FLOOR_VER, tile_list = TileList}) ->
    NewTileList = [do_secret_tile_ver(SecretTile) || SecretTile <- TileList],
    SecretFloor#secret_floor{tile_list = NewTileList};
do_secret_floor_ver(S) ->
    ?ERR("位面层数版本号转换错误"),
    S.

%%位面租借英雄版本转换
do_load_partner_ver(LoadPartner = #load_partner{ver = ?SECRET_DUN_LOAD_PARTNER_VEER}) ->
    LoadPartner;
do_load_partner_ver(S) ->
    ?ERR("位面租借英雄版本号转换错误"),
    S.

%%位面背包版本转换
do_secret_item_ver(SecretItem = #secret_item{ver = ?SECRET_DUN_ITEM_VER}) ->
    SecretItem;
do_secret_item_ver(S) ->
    ?ERR("位面背包版本号转换错误"),
    S.


%%位面格子版本转换
do_secret_tile_ver(SecretTile = #secret_tile{ver = ?SECRET_TILE_VER}) ->
    SecretTile;
do_secret_tile_ver(S) ->
    ?ERR("位面格子版本号转换错误"),
    S.