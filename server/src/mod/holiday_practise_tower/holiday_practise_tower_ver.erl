%%----------------------------------------------------
%% 英灵武神殿版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_practise_tower_ver).
-export([
    do/1
    ,do_rank/1
]).
-include("common.hrl").
-include("role.hrl").
-include("holiday_practise_tower.hrl").

%% 英灵武神殿版本转换
%%do({m_holiday_practise_tower, Ver, CampId, Id, Time, LastBuyTime, LastAnewTime, UpdateUnixTime, HpRadio, IsCombat, SaveList, Ext}) ->
%%    do({m_holiday_practise_tower, Ver, CampId, Id, Time, LastBuyTime, LastAnewTime, UpdateUnixTime, HpRadio, IsCombat, ?false, SaveList, Ext});
do(Data = #m_holiday_practise_tower{ver = ?M_HOLIDAY_PRACTISE_TOWER_VER}) ->
    {ok, Data};
do(_) ->
    {false, ?T("英灵武神殿数据转换失败")}.


%%英灵武神殿排行榜版本转换
do_rank(Data = #holiday_practise_tower_rank{ver = ?M_HOLIDAY_PRACTISE_TOWER_RANK_VER, rank_list = RankList, old_rank_list = OldRankList}) ->
    NewRankList = [do_rank_list(R) || R <- RankList],
    NewOldRankList = [do_rank_list(R1) || R1 <- OldRankList],
    {ok, Data#holiday_practise_tower_rank{rank_list = NewRankList, old_rank_list = NewOldRankList}};
do_rank(Data) ->
    ?ERR("英灵武神殿排行榜数据版本转换未知旧数据"),
    {ok, Data}.

do_rank_list(Data = #practise_role_rank{ver = ?M_HOLIDAY_PRACTISE_TOWER_RANK_ROLE_VER}) ->
    Data;
do_rank_list(Data) ->
    ?ERR("英灵武神殿玩家排行榜数据版本转换未知旧数据"),
    Data.


