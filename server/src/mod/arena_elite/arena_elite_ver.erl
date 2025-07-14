%%----------------------------------------------------
%% 精英赛版本处理
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_ver).
-export([
    do/1
    ,do_log_ver/1
    ,do_log_list_ver/1
    ,do_partner_hurt_ver/1
    ,do_rank_ver/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").
-include("combat.hrl").

%% @doc partner_bag 版本转换
do({m_arena_elite, Ver = 2, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
    HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens}) ->
    OldRank = [],
    do({m_arena_elite, Ver + 1, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
        HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens,
        OldRank}
    );
do({m_arena_elite, Ver = 3, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
    HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens, OldRank}) ->
    DayPointCount = [],
    Log = arena_elite_lib:init_log(),
    Extra = [],
    do({m_arena_elite, Ver + 1, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
        HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens, OldRank,
        DayPointCount, Log, Extra}
    );
do({m_arena_elite, Ver = 4, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
    HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens, OldRank,
    DayPointCount, Log, Extra}) ->
    LastResetTime = 0,
    MaxDayBuyCount = arena_elite_data:get_constant(buy_count),
    do({m_arena_elite, Ver + 1, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
        HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens, OldRank,
        DayPointCount, Log, Extra, LastResetTime, MaxDayBuyCount}
    );
do({m_arena_elite, Ver = 5, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
    HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens, OldRank,
    DayPointCount, Log, Extra, LastResetTime, MaxDayBuyCount}) ->
    IsSkip = 0,
    do({m_arena_elite, Ver + 1, Lev, InitLev, Period, Score, DayCombatCount, DayBuyCount, FristRefTime, RefCount, MatchCdTime,
        HadCombatNum, AccCombatNum, LevReward, LastCombatId, PromotedInfo, RivalInfo, Defens, OldRank,
        DayPointCount, Log, Extra, LastResetTime, MaxDayBuyCount, IsSkip}
    );
do(M = #m_arena_elite{ver = ?M_ARENA_ELITE_VER, log = Log}) ->
    NewLog = [do_m_arena_elite_log_ver(L) || L <- Log],
    {ok, M#m_arena_elite{log = NewLog}};
do(M) ->
    ?ERR("未知的旧数据:~w", [M]),
    {ok, M}.

%% 个人战绩版本转换(加了赛区和排名)
do_m_arena_elite_log_ver({m_arena_elite_log, Ver = 1, Period, MaxLev, MaxScore, CombatWinCount1, CombatAllCount1, CombatWinCount2, CombatAllCount2, MaxDps,
    MvpInfo, WinningStreak, WinningStreakNow, BeastRivlInfo, Extra}) ->
    LogZoneId = 0,
    LogRank = 0,
    do_m_arena_elite_log_ver({m_arena_elite_log, Ver + 1, Period, MaxLev, MaxScore, CombatWinCount1, CombatAllCount1, CombatWinCount2, CombatAllCount2, MaxDps,
        MvpInfo, WinningStreak, WinningStreakNow, BeastRivlInfo, Extra, LogZoneId, LogRank});
do_m_arena_elite_log_ver(M = #m_arena_elite_log{ver = ?arena_arena_elite_log_ver, beast_rivl_info = BeastRivlInfo}) ->
    NewBeastRivlInfo = do_beast_rivl_info_ver(BeastRivlInfo),
    M#m_arena_elite_log{beast_rivl_info = NewBeastRivlInfo};
do_m_arena_elite_log_ver(M) ->
    ?ERR("未知的个人战绩旧数据:~w", [M]),
    M.
do_beast_rivl_info_ver({arena_elite_role_best, Id, Name, Lev, Sex, Gid, GName, Face, Power, LookId, Score, EliteLev, Time, AvatarId, IsKing, Extra}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_beast_rivl_info_ver({arena_elite_role_best, Id, Name, Lev, Sex, Gid, GName, Face, Power, LookId, Score, EliteLev, Time, AvatarId, IsKing, Extra, FaceUpdateTime, FaceFile});
do_beast_rivl_info_ver(Data = #arena_elite_role_best{}) ->
    Data;
do_beast_rivl_info_ver(Data) ->
    ?ERR("未知的个人战绩最佳对手旧数据:~w", [Data]),
    Data.

%% 排名版本转换
do_rank_ver({arena_elite_rank, Ver = 1, Rank, Id, Name, Power, Lev, Face, LookId, Score, EliteLev, Time, AvatarId}) ->
    FaceUpdateTime = 0,
    FaceFile = <<>>,
    do_rank_ver({arena_elite_rank, Ver + 1, Rank, Id, Name, Power, Lev, Face, LookId, Score, EliteLev, Time, AvatarId, FaceUpdateTime, FaceFile}) ;
do_rank_ver(Data = #arena_elite_rank{ver = 1}) ->
    do_rank_ver(Data#arena_elite_rank{ver = 2});
do_rank_ver(Data = #arena_elite_rank{ver = ?arena_arena_elite_rank_ver}) ->
    Data;
do_rank_ver(Data) ->
    ?ERR("未知的排名旧数据:~w", [Data]),
    Data.

%% 日志版本转换(伤害统计增加了字段)
do_log_ver(Data = #role_arena_elite_log{list = List}) ->
    NList = [do_log_list_ver(T) || T <- List],
    Data#role_arena_elite_log{list = NList};
do_log_ver({ZoneId, List}) ->
    NList = [do_log_list_ver(T) || T <- List],
    {ZoneId, NList}.
do_log_list_ver({arena_elite_log, Id, AtkId, AtkName, AtkFace, AtkLev, AtkRank, AtkEliteLev,
    DefId, DefName, DedFace, DefLev, DefRank, DedEliteLev, Ret, WinCount, LoseCount, CombatType, ReplayList, Time}) ->
    AtkFaceUpdateTime = 0,
    AtkFaceFile = <<>>,
    DefFaceUpdateTime = 0,
    DefFaceFile = <<>>,
    do_log_list_ver({arena_elite_log, Id, AtkId, AtkName, AtkFace, AtkLev, AtkRank, AtkEliteLev,
        DefId, DefName, DedFace, DefLev, DefRank, DedEliteLev, Ret, WinCount, LoseCount, CombatType, ReplayList, Time,
        AtkFaceUpdateTime, AtkFaceFile, DefFaceUpdateTime, DefFaceFile});
do_log_list_ver(T = #arena_elite_log{replay_list = ReplayList}) ->
    NReplayList = [do_log_replay_ver(Data) || Data <- ReplayList],
    T#arena_elite_log{replay_list = NReplayList}.
do_log_replay_ver({Round, Info = #arena_replay_info{ext = Ext}}) ->
    case lists:keyfind(1, 1, Ext) of
        {1, L = [_|_]} ->
            NL = [do_partner_hurt_ver(T) || T <- L],
            {Round, Info#arena_replay_info{ext = lists:keystore(1, 1, Ext, {1, NL})}};
        _ ->
            {Round, Info}
    end.
do_partner_hurt_ver({Type, PartnerHurt}) ->
    {Type, [do_partner_hurt_ver2(T) || T <- PartnerHurt]}.
do_partner_hurt_ver2({partner_hurt, MasterId, Id, Bid, Star, Lev, CampType, Dps, Cure}) ->
    #partner_hurt{
        master_id = MasterId,
        id = Id,
        bid = Bid,
        star = Star,
        lev = Lev,
        camp_type = CampType,
        dps = Dps,
        cure = Cure,
        ext_data = []
    };
do_partner_hurt_ver2({partner_hurt, MasterId, Id, Bid, Star, Lev, CampType, Dps, Cure, ExtData}) ->
    #partner_hurt{
        master_id = MasterId,
        id = Id,
        bid = Bid,
        star = Star,
        lev = Lev,
        camp_type = CampType,
        dps = Dps,
        cure = Cure,
        ext_data = ExtData,
        be_hurt = 0
    };
do_partner_hurt_ver2(P = #partner_hurt{}) ->
    ?DEBUG("日志伤害统计数据版本转换", []),
    P.