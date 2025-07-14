%%----------------------------------------------------
%% 公会秘境版本转换
%%
%% @author linguohui
%%----------------------------------------------------
-module(guild_secret_area_ver).
-export([
    do/1
    ,do_rank/1
]).
-include("common.hrl").
-include("role.hrl").
-include("guild_secret_area.hrl").

%% 公会秘境数据版本转换
do({guild_secret_area, Ver = 1, Id, BossDetail, BossList, Number, FailBossList}) ->
    LastCrusade = 0,
    do({guild_secret_area, Ver + 1, Id, BossDetail, BossList, Number, FailBossList, LastCrusade});
do(Data = #guild_secret_area{ver = ?guild_secret_area_ver, boss_detail = BossDetail}) ->
    NewBossDetail = do_boss_detail(BossDetail),
    NewData = Data#guild_secret_area{boss_detail = NewBossDetail},
    {ok, NewData};
do(_) ->
    {false, ?T("公会秘境数据转换失败")}.

%%转换Boss数据
do_boss_detail({boss_detail, Ver = 1, Bid, Hp, MaxHp, EndTime, CountTime}) ->
    KillTime = 0,
    do_boss_detail({boss_detail, Ver + 1, Bid, Hp, MaxHp, EndTime, CountTime, KillTime});
do_boss_detail(Data = #boss_detail{ver = ?guild_boss_ver}) ->
    Data;
do_boss_detail(Data) ->
    ?ERR("公会秘境boss数据转换失败"),
    Data.

%% 公会秘境排行榜数据版本转换
do_rank(Data = #guild_secret_area_rank{ver = ?guild_secret_area_rank_ver, rank_detail = RankDetailList}) ->
    NewRankDetailList = [do_rank_detail(RankDetail) || RankDetail <- RankDetailList],
    NewData = Data#guild_secret_area_rank{rank_detail = NewRankDetailList},
    {ok, NewData};
do_rank(_) ->
    {false, ?T("公会秘境排行榜数据转换失败")}.

%%排行榜细节转换
do_rank_detail(Data = #secret_rank{ver = ?secret_rank_ver, dps_list = DpsList}) ->
    NewDpsList = [do_dps(Dps) || Dps <- DpsList],
    NewData = Data#secret_rank{dps_list = NewDpsList},
    NewData;
do_rank_detail(Data) ->
    ?ERR("公会秘境排行榜细节转换失败"),
    Data.

%%玩家排行榜信息转换
do_dps({role_rank, Ver = 1, Rid, Lev, FaceId, AvatarBid, Name, Dps, Rank, MaxDps, Power}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_dps({role_rank, Ver + 1, Rid, Lev, FaceId, AvatarBid, Name, Dps, Rank, MaxDps, Power, FaceUpdateTime, FaceFile});
do_dps(Data = #role_rank{ver = ?role_rank_ver}) ->
    Data;
do_dps(Data) ->
    ?ERR("公会秘境排行榜玩家排行榜信息转换失败"),
    Data.

