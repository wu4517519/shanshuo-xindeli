%%----------------------------------------------------
%% 年兽活动版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_nian_ver).
-export([
    do/1
    ,do_mgr/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_nian.hrl").

%%版本转换
do({m_holiday_nian, Ver = 1, CampId, Now, TileList, UpdateTime, RedPacketUpdateTime, TimerMonsterUpdateTime,
    MapId, Bag, BagNextId, Power, PowerUnixTime, TimerMonsterCombatTime, GoldMonsterCombatTime, Collection, OldData}) ->
    IsGold = ?false,
    Face = [],
    Player = [],
    PlayerUnixTime = 0,
    do({m_holiday_nian, Ver + 1, CampId, Now, TileList, UpdateTime, RedPacketUpdateTime, TimerMonsterUpdateTime, MapId,
        Bag, BagNextId, Power, PowerUnixTime, TimerMonsterCombatTime, GoldMonsterCombatTime, Collection, OldData, IsGold,
        Face, Player, PlayerUnixTime});
do(Data = #m_holiday_nian{ver = ?M_HOLIDAY_NIAN_VER, tile_list = TileList, bag = ItemList, player = Players}) ->
    NewTileList = [do_tile_ver(Tile) || Tile <- TileList],
    NewItemList = [do_item_ver(Item) || Item <- ItemList],
    NewPlayers = [do_play_ver(Player) || Player <- Players],
    {ok, Data#m_holiday_nian{tile_list = NewTileList, bag = NewItemList, player = NewPlayers}};
do(Data) ->
    ?ERR("年兽活动数据版本转换未知旧数据"),
    {ok, Data}.

%%格子数据结构版本转换
do_tile_ver(Tile = #nian_tile{ver = ?NIAN_TILE_VER}) ->
    Tile;
do_tile_ver(T) ->
    ?ERR("年兽活动格子版本号转换错误"),
    T.

%%背包数据结构版本转换
do_item_ver(Item = #holiday_nian_item{ver = ?NIAN_ITEM_VER}) ->
    Item;
do_item_ver(I) ->
    ?ERR("年兽活动背包版本号转换错误"),
    I.

%%年兽交互玩家结构版本转换
do_play_ver(Player = #player{ver = ?HOLIDAY_NIAN_PLAYERS_VER}) ->
    Player;
do_play_ver(P) ->
    ?ERR("年兽交互玩家版本号转换错误"),
    P.

%%年兽活动管理器版本转换
do_mgr({holiday_nian, Ver = 1, PlatformZone, CampId, UpdateTime, Val, TimerEventList, RedPacketUpdateTime,  LastRedPacketNum,  RedPacketInformation,
    TimerMonsterTime,  TimerMonsterEndUnixtime, TimerMonsterRank,  GoldMonsterEndUnixtime, GoldMonsterRank}) ->
    RedPacketRadio = 0,
    do_mgr({holiday_nian, Ver + 1, PlatformZone, CampId, UpdateTime, Val, TimerEventList, RedPacketUpdateTime,  LastRedPacketNum,  RedPacketInformation,
        TimerMonsterTime,  TimerMonsterEndUnixtime, TimerMonsterRank,  GoldMonsterEndUnixtime, GoldMonsterRank, RedPacketRadio});
do_mgr(Data = #holiday_nian{ver = ?HOLIDAY_NAIN_MGR_VER, timer_monster_rank = TimerMonsterRank, gold_monster_rank = GoldMonsterRank}) ->
    NewTimerMonsterRank = [do_rank_ver(TimerRank) || TimerRank <- TimerMonsterRank],
    NewGoldMonsterRank = [do_rank_ver(GoldRank) || GoldRank <- GoldMonsterRank],
    {ok, Data#holiday_nian{timer_monster_rank = NewTimerMonsterRank, gold_monster_rank = NewGoldMonsterRank}};
do_mgr(Data) ->
    ?ERR("年兽活动管理器数据版本转换未知旧数据"),
    {ok, Data}.

%%年兽活动管理器排行榜版本转换
do_rank_ver(Rank = #role_monster_rank{ver = ?ROLE_MONSTER_RANK_VER}) ->
    Rank;
do_rank_ver(Rank ) ->
    ?ERR("年兽活动管理器排行榜版本转换错误"),
    Rank.



