%%----------------------------------------------------
%% 竞技场
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena).
-export([
    gm_apply_reward_refresh/1
    ,init/0
    ,login/1
    ,zero_flush/1
    ,five_flush/1
    ,apply_reward_refresh/1
    ,gm/2
    ,role_score_lev/1
    ,push/1
    ,push_list/2
    , push_season_reward/1
    ,push_def_lose/1
    ,check_open/1
    ,init_refresh_list/1
    ,refresh_list/1
    ,get_target_info/2
    ,find_partner/3
    ,buy_combat_num/2
    ,combat/3
    ,combat_over/4
    ,season_reward/2
    ,add_log/2
    ,set_formation/2
    ,set_best_rank/2
    ,can_skip_combat/1
    ,merge_flush/1
    ,del_target_log/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena.hrl").
-include("formation.hrl").
-include("combat.hrl").
-include("partner.hrl").
-include("attr.hrl").
-include("var.hrl").
-include("gain.hrl").
-include("vip.hrl").
-include("timer.hrl").
-include("log.hrl").
-include("buff.hrl").
-include("trigger.hrl").
-include("assets.hrl").
-include("avatar.hrl").
-include("replay_hall.hrl").
-include("sprite.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc GM赛季奖励重置操作
-spec gm_apply_reward_refresh(#role{}) -> {ok, #role{}} | ok.
gm_apply_reward_refresh(Role = #role{m_arena = MArena}) ->
    NewMArena = MArena#m_arena{season_reward = [], had_combat_num = 0, season_ref_time = 0},
    NewRole = Role#role{m_arena = NewMArena},
    push_season_reward(NewRole),
    {ok, NewRole}.

%% @doc 数据初始化
-spec init() -> #m_arena{}.
init() -> #m_arena{can_combat_num = arena_data:vip_free(0)}.

%% @doc 角色登录处理
-spec login(#role{}) -> ok | {ok, #role{}}.
login(Role = #role{id = RoleId, m_arena = #m_arena{ref_list = [_ | _]}}) ->
%%    Role1 = replace_formation(Role),
    NRole = set_reward_timer(Role),
    arena_mgr:sync_role(NRole, all),
    arena_champion_mgr:sync_role(NRole, all),
    Rank = arena_lib:role_rank(RoleId),
    {ok, NRole2} = set_best_rank(NRole, Rank),
    {ok, NRole2};
login(_) ->
    ok.

%% 若推图真容战力大于竞技场战力，自动替换（改版暂时先屏蔽）
%%replace_formation(Role) ->
%%    #formation_sys{type = FormationType1, pos_info = PosInfo1} = formation:get_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
%%    {NewFormationType1, _, NewPosInfo1} = formation_lib:replace_sys_formation(Role, ?COMBAT_TYPE_ARENA, FormationType1, PosInfo1),
%%    Role1 =
%%        case FormationType1 =/= NewFormationType1 orelse PosInfo1 =/= NewPosInfo1 of
%%            true ->
%%                {ok, RoleT1} = arena:set_formation(Role, #formation_sys{id = ?FORMATION_SYS_TYPE_ARENA, type = NewFormationType1, pos_info = NewPosInfo1}),
%%                RoleT1;
%%            _ -> Role
%%        end,
%%    #formation_sys{type = FormationType2, pos_info = PosInfo2} = formation:get_sys_formation(Role1, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
%%    {NewFormationType2, _, NewPosInfo2} = formation_lib:replace_sys_formation(Role1, ?COMBAT_TYPE_ARENA_CHAMPION, FormationType2, PosInfo2),
%%    case FormationType2 =/= NewFormationType2 orelse PosInfo2 =/= NewPosInfo2 of
%%        true ->
%%            case arena_champion:set_formation(Role1, #formation_sys{id = ?FORMATION_SYS_TYPE_ARENA_CHAMPION, type = NewFormationType1, pos_info = NewPosInfo1}) of
%%                {ok, Role2} ->
%%                    Role2;
%%                _ -> Role1
%%            end;
%%        _ -> Role1
%%    end.

%% @doc 0点更新
%%zero_flush(Role = #role{m_arena = MArena = #m_arena{ref_time = RefTime, ref_list = [#arena_f{id = RoleId} | _]}}) ->
%%    Now = date:unixtime(),
%%    case Now >= RefTime + ?day_s(1) of %% 今天打过就不更新了，减少下压力 在线同时刷新会相互取数据超时
%%        true ->
%%            RefList = match(Role, false, [RoleId]),
%%            NewRefTime = date:unixtime() + arena_data:get_const(ref_time),
%%            NRole = Role#role{m_arena = MArena#m_arena{ref_list = RefList, ref_time = NewRefTime, buff_id = 0}},
%%            push_list(NRole, 1),
%%            {ok, NRole};
%%        _ ->
%%            {ok, Role}
%%    end;
zero_flush(Role) ->
    {ok, Role}.

%% @doc 5点更新
-spec five_flush(#role{}) -> {ok, #role{}}.
five_flush(Role = #role{m_arena = MArena, m_vip = #m_vip{lev = VipLev}}) ->
    NRole = Role#role{m_arena = MArena#m_arena{can_combat_num = arena_data:vip_free(VipLev), buy_combat_num = 0, cont_win = 0}},
    push(NRole),
    {ok, NRole}.

%% @doc 设置奖励重置时间
set_reward_timer(Role = #role{m_arena = #m_arena{season_ref_time = RefTime}}) when RefTime > 0 ->
    Now = date:unixtime(),
    role_timer:set(#timer{id = reward_refresh_timer, m = ?MODULE, f = apply_reward_refresh, timeout = max(1, RefTime - Now) * 1000}, Role);
set_reward_timer(Role) ->
    Role.

%% @doc 赛季奖励重置操作
-spec apply_reward_refresh(#role{}) -> {ok, #role{}} | ok.
apply_reward_refresh(Role = #role{m_arena = MArena = #m_arena{season_ref_time = RefTime}}) ->
    Now = date:unixtime(),
    case Now >= RefTime of
        true ->
            NewMArena = MArena#m_arena{season_reward = [], had_combat_num = 0, season_ref_time = 0},
            NewRole = Role#role{m_arena = NewMArena},
            push_season_reward(NewRole),
            {ok, NewRole};
        _ ->
            ok
    end.

%% @doc 竞技场gm
-spec gm(#role{}, tuple()) -> {ok, #role{}}.
gm(Role, {add_score, AddScore}) ->
    NowScore = arena_lib:role_score(Role#role.id),
    {ok, AR} = role_convert:do(arena_role, Role),
    NewAR = AR#arena_role{score = NowScore + AddScore},
    arena_mgr:update_role(NewAR, AddScore),
    {ok, Role};
gm(Role = #role{m_arena = MArena}, {reset_reward}) ->
    NRole = Role#role{m_arena = MArena#m_arena{season_ref_time = date:unixtime() + 10}},
    NewRole = set_reward_timer(NRole),
    {ok, NewRole};
gm(Role = #role{m_arena = MArena}, {reset_cool}) ->
    NRole = Role#role{m_arena = MArena#m_arena{ref_time = 0}},
    push(NRole),
    {ok, NRole}.

%% @doc 获取角色段位
-spec role_score_lev(#role{}) -> pos_integer().
role_score_lev(#role{m_arena = #m_arena{ref_list = []}}) -> 
    0;
role_score_lev(#role{id = RoleId}) ->
    Score = arena_lib:role_score(RoleId),
    Data = arena_data:get_score(Score),
    maps:get(index, Data, 1).

%% @doc 推送基本信息
-spec push(#role{}) -> ok.
push(#role{id = RoleId, m_arena = #m_arena{cont_win = ContWin, can_combat_num = CanCombatNum, buy_combat_num = BuyCombatNum, ref_time = RefTime}}) ->
    {Rank, Score} = 
    case arena_lib:get_role(RoleId) of
        {ok, #arena_role{rank = Rank0, score = Score0}} -> 
            {Rank0, Score0};
        _ ->
            {0, arena_data:get_const(init_score)}
    end,
    ArenaInfo = sys_env:get(arena_state, #{}),
    SeasonStartTime = maps:get(season_start_time, ArenaInfo, 0),
    %% SeasonEndTime = maps:get(season_reward_time, ArenaInfo, 0),
    SeasonEndTime = maps:get(season_end_time, ArenaInfo, 0),
    sys_conn:pack_send(20200, {Rank, Score, CanCombatNum, BuyCombatNum, RefTime, SeasonStartTime, SeasonEndTime, ContWin}),
    ok.

%% @doc 推送挑战列表
-spec push_list(#role{}, non_neg_integer()) -> ok.
push_list(#role{id = RoleId, m_arena = #m_arena{ref_list = RefList}}, Type) ->
    Score = arena_lib:role_score(RoleId),
    CliList = to_list_cli(RefList, Score, []),
    sys_conn:pack_send(20201, {CliList, Type}),
    ok.
to_list_cli([], _SelfScore, L) ->
    util:keys_sort([9], L);
to_list_cli([#arena_f{id = {Rid, SrvId}, idx = Idx, name = Name0, lev = Lev0, sex = Sex, face = Face0, power = Power0, status = Status, pos_info = PosInfo, face_update_time = FaceUpdateTime, face_file = FaceFile, gid = {Gid, GSrvId}, gname = GName} | T], SelfScore, L) ->
    Score0 = arena_lib:role_score({Rid, SrvId}),
    GetScore = calc_get_score(win, SelfScore, Score0),
%%    PList = [{Pos, Bid, PLev, Star, BreakLev} || #arena_f_pos{pos = Pos, bid = Bid, lev = PLev, star = Star, break_lev = BreakLev} <- PosInfo],
    PList = to_p_list(PosInfo, no_quality),
%%    Rank = arena_lib:role_rank({Rid, SrvId}),
%%    {Name, Score, Face, Lev, Power} = case arena_data:get_const(hide_rank) > 0 andalso Rank > 0 andalso arena_data:get_const(hide_rank) >= Rank andalso Score0 >= arena_data:get_const(hide_min_score) of
%%        true -> {?T("神秘人"), 0, 9999, 0, 0};
%%        _ -> {Name0, Score0, Face0, Lev0, Power0}
%%    end,
    Data = {Idx, Rid, SrvId, Name0, Lev0, Sex, Face0, Power0, Score0, GetScore, Status, PList, FaceUpdateTime, FaceFile, Gid, GSrvId, GName},
    to_list_cli(T, SelfScore, [Data | L]).

to_p_list(PosInfo, Type) ->
    Fun = fun(#arena_f_pos{pos = Pos, quality = Quality, bid = Bid, lev = PLev, star = Star, break_lev = BreakLev, ext = P}, Acc) ->
        NewP = partner_ver:do_partner_ver(P),
        Skin = NewP#partner.use_skin,
        ResonateLev = NewP#partner.resonate_lev,
        case Type == quality of
            true ->
                [{Pos, Bid, PLev, Quality, Star, BreakLev, Skin, ResonateLev} | Acc];
            _ ->
                [{Pos, Bid, PLev, Star, BreakLev, Skin, ResonateLev} | Acc]
        end
    end,
    lists:foldl(Fun, [], PosInfo).

%% @doc 推送赛季挑战奖励
-spec push_season_reward(#role{}) -> ok.
push_season_reward(#role{m_arena = #m_arena{had_combat_num = HadCombatNum, season_reward = Reward}}) ->
    sys_conn:pack_send(20208, {HadCombatNum, Reward}),
    ok.

%% @doc 推送防守失败信息
-spec push_def_lose(#role{}) -> ok.
push_def_lose(#role{id =RoleId}) ->
    N = var:get_role_var(RoleId, other, ?var_role_var_arena_def_lose, 0),
    Flag = util:if_true(N > 0, 1, 0),
    sys_conn:pack_send(20223, {Flag}),
    ok.

%% @doc 功能开放判断
-spec check_open(#role{}) -> true | false.
check_open(Role = #role{lev = Lev}) ->
    MaxDunId = dungeon:max_dun_id(Role),
    Lev >= arena_data:get_const(limit_lev) andalso MaxDunId >= arena_data:get_const(dun_id).

%% @doc 判断是否能跳过战斗
-spec can_skip_combat(#role{}) -> true | {false, binary()}.
can_skip_combat(#role{m_arena = #m_arena{had_combat_num = HadNum}}) ->
    Num = arena_data:get_const(arena_skip_count), 
    case HadNum >= Num of
        true -> true;
        _ -> {false, util:fbin(?T("需要赛季挑战~w次后才能跳过战斗"), [Num])} 
    end.

%% @doc 初始刷新列表处理
-spec init_refresh_list(#role{}) -> #role{}.
init_refresh_list(Role = #role{m_arena = MArena = #m_arena{ref_list = []}}) ->
    case check_open(Role) of
        true ->
            Now = date:unixtime(),
            RefList = match(Role, true, []),
            Role#role{m_arena = MArena#m_arena{ref_list = RefList, ref_time = Now}};
        _ ->
            Role 
    end;
init_refresh_list(Role = #role{m_arena = MArena = #m_arena{ref_time = RefTime, ref_list = RL = [#arena_f{} | _]}}) ->
    Now = date:unixtime(),
    case Now >= RefTime + ?day_s(1) of %% 超过24小时的列表就刷新掉
        true ->
            ExcludeIds = [RoleIdT || #arena_f{id = RoleIdT} <- RL],
            RefList = match(Role, false, ExcludeIds),
            NewRefTime = date:unixtime() + arena_data:get_const(ref_time),
            NRole = Role#role{m_arena = MArena#m_arena{ref_list = RefList, ref_time = NewRefTime}},
            NRole;
        _ ->
            Role
    end;
init_refresh_list(Role) ->
    Role.

%% @doc 手动刷新列表处理
-spec refresh_list(#role{}) -> {ok, #role{}} | {false, binary()}.
refresh_list(Role = #role{m_arena = MArena = #m_arena{ref_time = RefTime, ref_list = RL}}) ->
    Now = date:unixtime(),
    case Now >= RefTime of 
        false ->
            {false, ?T("刷新冷却中，请稍等")};
        true ->
            RL1 = lists:sublist(RL, util:rand(1, 3)),
            ExecludeIds = [RoleId || #arena_f{id = RoleId} <- RL1],
            RefList = match(Role, false, ExecludeIds),
            NewRefTime = Now + arena_data:get_const(ref_time),
            NRole = Role#role{m_arena = MArena#m_arena{ref_list = RefList, ref_time = NewRefTime, buff_id = 0}},
            push(NRole),
            push_list(NRole, 0),
            {ok, NRole}
    end;
refresh_list(_Role) ->
    {false, ?T("竞技场未开放")}.

%% @doc 伙伴刷新处理
match(Role, IsFirst, ExecludeIds) ->
    Score = arena_lib:role_score(Role#role.id),
    match(Role, IsFirst, ExecludeIds, Score).
match(Role, IsFirst, ExecludeIds, Score) ->
    ArenaInfo = sys_env:get(arena_state, #{}),
    SeasonIdx = maps:get(season_idx, ArenaInfo, 1),
    MyRank = arena_lib:role_rank(Role#role.id),
    do_match_(Role, ?arena_match_num, Score, MyRank, SeasonIdx, IsFirst, ExecludeIds, []).
do_match_(_Role, 0, _Score, _MyRank, _SeasonIdx, _IsFirst, _ExecludeIds, L) ->
    L1 = util:keys_sort([{asc, #arena_f.power}], L),
    list_util:set_idx(L1, #arena_f.idx);
do_match_(Role = #role{m_arena = #m_arena{ref_list = _RefList}}, Idx, Score, MyRank, SeasonIdx, IsFirst, ExecludeIds, L) ->
    RefId = util:if_true(IsFirst, Idx + 10, Idx),
    ArenaF = 
    case Score >= arena_data:get_const(protect_score) of 
        true when IsFirst =/= true -> %% 大于保护积分 尝试匹配玩家
            %% match_player(Role, Idx, Score, RefId, ExecludeIds, L);
            match_player_new(Role, Idx, Score, MyRank, RefId, ExecludeIds, L);
        false when Idx =:= ?arena_match_num andalso IsFirst =/= true ->  %% 若低于保护分，则尝试给玩家匹配一个玩家
            %% match_player(Role, Idx, Score, RefId, ExecludeIds, L);
            match_player_new(Role, Idx, Score, MyRank, RefId, ExecludeIds, L);
        _ ->
            gen_robot(Role, Idx, RefId) 
    end,
    do_match_(Role, Idx - 1, Score, MyRank, SeasonIdx, IsFirst, ExecludeIds, [ArenaF | L]).
do_match_by_score([], _N, _ExcludeRoleIds) ->
    false;
do_match_by_score([{MinScore, MaxScore, MinPower, MaxPower} | T], N, ExcludeRoleIds) ->
    %% MS = ets:fun2ms(fun(R = #arena_role{score = Score}) when Score >= MinScore andalso Score =< MaxScore -> R end),
    MS = ets:fun2ms(fun(R = #arena_role{score = Score, max_power = Power}) when Score >= MinScore andalso Score =< MaxScore andalso Power >= MinPower andalso Power =< MaxPower -> R end),
    case ets:select(arena_role, MS, N) of 
        {L1, _}  -> %% 根据条件搜索 
            case [I || I = #arena_role{id = RoleId} <- L1, not lists:member(RoleId, ExcludeRoleIds)] of 
                L2 = [_ | _] -> {ok, L2};
                _ -> do_match_by_score(T, N, ExcludeRoleIds)
            end;
        _ -> do_match_by_score(T, N, ExcludeRoleIds)
    end.

%% 匹配真实玩家算法2
match_player_new(Role = #role{id = RoleId, max_power = MaxPower}, Idx, MyScore, MyRank, RefId, ExecludeIds, L) ->
    ExcludeRoleIds = [RoleId1 || #arena_f{id = RoleId1} <- L],
    NewExecludeIds = [RoleId | ExcludeRoleIds] ++ ExecludeIds,
    #{score_range := ScoreRange, power_range := PowerRange} = arena_data:get_ref(RefId),
    MatchPowers = [{round(MinPowerRatio * MaxPower / 1000), round(MaxPowerRatio * MaxPower / 1000)} || {MinPowerRatio, MaxPowerRatio} <- PowerRange],
    Score = MyScore * util:rand(980, 1020) / 1000,
    MatchScores = lists:concat([[{round(MinScoreRatio * Score / 1000), round(MaxScoreRatio * Score / 1000), MinPower, MaxPower2} || {MinPower, MaxPower2} <- lists:sublist(MatchPowers,N)] || {MinScoreRatio, MaxScoreRatio, N} <- ScoreRange]),
    case do_match_by_rank_score(MatchScores, MyRank, NewExecludeIds) of
        {ok, R = #arena_role{}} ->
            gen_arena_f(Role, Idx, RefId, R);
        _ ->
            gen_robot(Role, Idx, RefId)
    end.
do_match_by_rank_score([], _MyRank, _ExecludeIds) ->
    false;
do_match_by_rank_score([{MinScore, MaxScore, MinPower, MaxPower} | T], MyRank, ExecludeIds) ->
    case do_match_by_rank_score_([{0,1},{0,-1}], util:rand(50,100), MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, null) of
        {ok, R} ->
            {ok, R};
        _ -> 
            case do_match_by_score([{MinScore, MaxScore, MinPower, MaxPower}], util:rand(50, 80), ExecludeIds) of
                {ok, L1 = [_ | _]} -> %% 根据条件搜索
                    [R | _] = lists:keysort(#arena_role.power, L1),
                    {ok, R};
                _ ->
                    do_match_by_rank_score(T, MyRank, ExecludeIds)
            end
    end.
do_match_by_rank_score_([], _N, _MyRank, _MinScore, _MaxScore, _MinPower, _MaxPower, _ExecludeIds, null) ->
    false;
do_match_by_rank_score_([], _N, _MyRank, _MinScore, _MaxScore, _MinPower, _MaxPower, _ExecludeIds, R) ->
    {ok, R};
do_match_by_rank_score_(_, 0, _MyRank, _MinScore, _MaxScore, _MinPower, _MaxPower, _ExecludeIds, R) ->
    {ok, R};
do_match_by_rank_score_([{I1,I2} | T], N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, R) ->
    Next = I1 + I2,
    Rank = MyRank + Next,
    case ets:lookup(arena_rank, Rank) of 
        [#arena_rank{id = RoleId, score = Score}] when Score >= MinScore andalso Score =< MaxScore ->
            case arena_lib:get_role(RoleId) of 
                {ok, R1 = #arena_role{name = _Name, max_power = Power}} when Power >= MinPower andalso Power =< MaxPower ->
                    case lists:member(RoleId, ExecludeIds) of 
                        true ->
                            do_match_by_rank_score_(T ++ [{Next, I2}], N - 1, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, R);
                        _ ->
                            NewR = compare_arena_role(R, R1),
                            do_match_by_rank_score_(T ++ [{Next, I2}], N - 1, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, NewR)
                    end;
                {ok, _R1} ->
                    %% ?DEBUG("rank=~w min_score=~w max_score=~w==~ts ~w", [Rank, MinPower, MaxPower, _R1#arena_role.name, _R1#arena_role.power]),
                    do_match_by_rank_score_(T ++ [{Next, I2}], N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, R);
                _ ->
                    do_match_by_rank_score_(T, N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, R) 
            end;
        [_R1] ->
            do_match_by_rank_score_(T ++ [{Next, I2}], N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, R);
        _ ->
            do_match_by_rank_score_(T, N, MyRank, MinScore, MaxScore, MinPower, MaxPower, ExecludeIds, R) 
    end.
compare_arena_role(null, R) -> R;
compare_arena_role(#arena_role{power = Power1}, R2 = #arena_role{power = Power2}) when Power1 > Power2 -> R2;
compare_arena_role(R1, _R2) -> R1.

%% 尝试匹配玩家
match_player(Role = #role{id = RoleId, max_power = MaxPower}, Idx, Score, RefId, ExecludeIds, L) ->
    #{score_range := ScoreRange, power_range := PowerRange} = arena_data:get_ref(RefId),
    MatchPowers = [{round(MinPowerRatio * MaxPower / 1000), round(MaxPowerRatio * MaxPower / 1000)} || {MinPowerRatio, MaxPowerRatio} <- PowerRange],
    MatchScores = lists:concat([[{round(MinScoreRatio * Score / 1000), round(MaxScoreRatio * Score / 1000), MinPower, MaxPower2} || {MinPower, MaxPower2} <- lists:sublist(MatchPowers,N)] || {MinScoreRatio, MaxScoreRatio, N} <- ScoreRange]),
    ExcludeRoleIds = [RoleId1 || #arena_f{id = RoleId1} <- L],
    case do_match_by_score(MatchScores, util:rand(50, 80), [RoleId | ExcludeRoleIds] ++ ExecludeIds) of
        {ok, L1} -> %% 根据条件搜索
            %% L2 = [{abs(MaxPower - R#arena_role.power), R} || R <- L1],
            L2 = [{R#arena_role.power, R} || R <- L1],
            L3 = lists:sublist(lists:keysort(1, L2), 1),
            L4 = [R || {_, R} <- L3],
            gen_arena_f(Role, Idx, RefId, util:rand_list(L4));
        _ ->
            gen_robot(Role, Idx, RefId)
    end.

gen_arena_f(Role, Idx, RefId, #arena_role{id = TarRoleId, name = Name, lev = Lev, sex = Sex, face = Face, power = Power}) ->
    case role_robot:get_role(TarRoleId) of 
        {ok, Robot = #role_robot{partners = Partners, face_file = FaceFile, face_update_time = FaceUpdateTime, gid = Gid, gname = GName}} ->
            #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA),
            Fun = fun(#formation_pos{pos = Pos, id = PId}) ->
                P = #partner{bid = Bid, lev = PLev, break_lev = BreakLev, quality = Quality, star = Star, power = PtnPower, all_attr = #attr{speed = Speed, atk = Atk, def = Def, hp_max = HpMax}} = lists:keyfind(PId, #partner.id, Partners),
                #arena_f_pos{pos = Pos, id = PId, bid = Bid, break_lev = BreakLev, lev = PLev, quality = Quality, star = Star, power = PtnPower, speed = Speed, atk = Atk, def = Def, hp = HpMax, ext = P}
            end,
            PList = [Fun(I) || I <- PosInfo],
            ?DEBUG("成功匹配到玩家:~ts==idx:~w power:~w pos_info:~w", [Name, Idx, Power, PosInfo]),
            #arena_f{id = TarRoleId, name = Name, idx = Idx, lev = Lev, sex = Sex, face = Face, power = Power, formation_type = FormationType, formation_lev = HallowsId, pos_info = PList, face_file = FaceFile, face_update_time = FaceUpdateTime, gid = Gid, gname = GName};
        _ ->
            gen_robot(Role, Idx, RefId)
    end.
gen_robot(Role = #role{partner_bag = #partner_bag{partner_list = PartnerList}, arena_max_power = MaxPower1, max_power = MaxPower2}, Idx, RefId) ->
    #{robot := RobotIds, robot_power := Powers} = arena_data:get_ref(RefId),
    {MinRatio, MaxRatio} = util:rand_list(Powers),
    PowerRatio = util:rand(MinRatio, MaxRatio),
    MaxPower = max(MaxPower1, MaxPower2),
    Power = round(MaxPower * PowerRatio / 1000),
    RobotId = util:rand_list(RobotIds),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    Sex = util:rand(0, 1),
    MaxNum = min(5, length(PartnerList)),
    AvgPower = Power div MaxNum,
    #{partners := Partners, formation := FormationType, lev := Lev1, face := Face, hallows := {HallowsId, _, _}} = robot:get(Role, RobotId, #{power => AvgPower, max_num => MaxNum}),
    PList = [#arena_f_pos{pos = PId, id = PId, bid = Bid, lev = PLev, break_lev = BreakLev, quality = Quality, star = Star, power = Power1, attr_ratio = PowerRatio, speed = Speed, atk = Atk, def = Def, hp = HpMax, ext = P} || P = #partner{id = PId, bid = Bid, lev = PLev, quality = Quality, star = Star, power = Power1, all_attr = #attr{speed = Speed, atk = Atk, def = Def, hp_max = HpMax}, break_lev = BreakLev} <- Partners],
    ArenaPower = lists:sum([PPower || #partner{power = PPower} <- Partners]),
    #arena_f{id = {Idx, <<>>}, idx = Idx, name = Name, sex = Sex, lev = Lev1, face = Face, power = ArenaPower, robot_id = RobotId, formation_type = FormationType, formation_lev = HallowsId, pos_info = PList}.

%% @doc 获取挑战玩家信息
-spec get_target_info(#role{}, role_id()) -> {ok, tuple()} | {false, binary()}.
get_target_info(#role{m_arena = #m_arena{ref_list = RefList}}, TarRoleId) ->
    case lists:keyfind(TarRoleId, #arena_f.id, RefList) of 
        #arena_f{id = {Rid, SrvId}, name = Name, lev = Lev, face = Face, power = Power, formation_type = FormationType, formation_lev = HallowsId, pos_info = PosInfo, face_update_time = FaceUpdateTime, face_file = FaceFile, gid = {Gid, GSrvId}, gname = GName} ->
            Score = arena_lib:role_score(TarRoleId),
%%            PList = [{Pos, Bid, PLev, Quality, Star, BreakLev} || #arena_f_pos{pos = Pos, bid = Bid, lev = PLev, quality = Quality, star = Star, break_lev = BreakLev} <- PosInfo],
            PList = to_p_list(PosInfo, quality),
            {ok, {Rid, SrvId, Name, Lev, Face, Power, Score, FormationType, HallowsId, PList, FaceUpdateTime, FaceFile, Gid, GSrvId, GName}};
        _ ->
            {false, ?T("目标不在列表中")}
    end.

%% @doc 获取挑战玩家英雄信息
-spec find_partner(#role{}, role_id(), pos_integer()) -> ok | {false, binary()}.
find_partner(Role = #role{m_arena = #m_arena{ref_list = RefList}}, TarRoleId, Pos) ->
    case lists:keyfind(TarRoleId, #arena_f.id, RefList) of
        #arena_f{robot_id = RobotId, pos_info = PosInfo} when RobotId > 0 ->
            case lists:keyfind(Pos, #arena_f_pos.pos, PosInfo) of
                #arena_f_pos{ext = P = #partner{}} ->
                    sys_conn:pack_send(11061, partner_share:to_share_data(Role, P)),
                    ok;
                #arena_f_pos{ext = P} ->
                    NewP = partner_ver:do_partner_ver(P),
                    sys_conn:pack_send(11061, partner_share:to_share_data(Role, NewP)),
                    ok;
                _ ->
                    {false, ?T("英雄不存在了")}
            end;
        #arena_f{pos_info = PosInfo} ->
            case lists:keyfind(Pos, #arena_f_pos.pos, PosInfo) of
                #arena_f_pos{id = PId, ext = OldP} ->
                    NOldP = partner_ver:do_partner_ver(OldP),
                    case role_robot:get_role(TarRoleId) of
                        {ok, #role_robot{partners = Partners}} ->
                            P = list_util:keyfind(PId, #partner.id, Partners, NOldP),
                            sys_conn:pack_send(11061, partner_share:to_share_data(Role, P)),
                            ok;
                        _ ->
                            {false, ?T("获取对方数据失败")}
                    end;
                _ ->
                    {false, ?T("英雄不存在了")}
            end;
        _ ->
            {false, ?T("目标不在列表中")}
    end.

%% @doc 购买挑战次数
-spec buy_combat_num(#role{}, pos_integer()) -> {ok, #role{}} | {false, binary()}.
buy_combat_num(_Role, BuyNum) when BuyNum =< 0 ->
    {false, ?T("购买次数不足")};
buy_combat_num(Role = #role{m_arena = MArena = #m_arena{buy_combat_num = BuyCombatNum}}, BuyNum) ->
    CombatItem = arena_data:get_const(arena_ticket),
    LossCfg = arena_data:get_const(ticket_price),
    Gain = format:val_to_gain([{CombatItem, BuyNum}], arena),
    Loss = format:val_to_loss([{ItemId, Num * BuyNum} || {ItemId, Num} <- LossCfg], arena),
    GL = Gain ++ Loss,
    case role_gain:do_notice(Role, GL) of
        {false, #loss{msg = Msg}} ->
            {false, Msg};
        {false, #gain{msg = Msg}} ->
            {false, Msg};
        {ok, Role1} ->
            NRole = Role1#role{m_arena = MArena#m_arena{buy_combat_num = BuyCombatNum + 1}},
            log:log_gain(GL, Role, NRole, ?log_arena, util:fbin("购买次数num:~w", [BuyCombatNum])),
            push(NRole),
            {ok, NRole}
    end.

%% @doc 挑战指定玩家
-spec combat(#role{}, role_id(), pos_integer()) -> {ok, #role{}} | {false, binary()}.
combat(Role = #role{m_arena = MArena = #m_arena{can_combat_num = CanCombatNum, ref_list = RefList, ref_time = RefTime}, power = Power}, TarRoleId, IsAuto) ->
    LossCfg = util:if_true(CanCombatNum > 0, [], arena_data:get_const(arena_ticketcost)),
    Loss = format:val_to_loss(LossCfg, arena),
    Now = date:unixtime(),
    case Now >= RefTime + ?day_s(1) of
        true ->
            ExcludeIds = [RoleIdT || #arena_f{id = RoleIdT} <- RefList],
            NewRefList = match(Role, false, ExcludeIds),
            NewRefTime = date:unixtime() + arena_data:get_const(ref_time),
            NRole = Role#role{m_arena = MArena#m_arena{ref_list = NewRefList, ref_time = NewRefTime}},
            push_list(NRole, 0),
            {false, ?T("挑战列表已失效，请重新选择挑战目标"), NRole};
        _ ->
            case role_gain:do(Role, Loss, #gain_loss_opts{need_notify_fail_item = true}) of
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {ok, NRole, _} ->
                    case lists:keyfind(TarRoleId, #arena_f.id, RefList) of
                        #arena_f{status = ?true} ->
                            {false, ?T("目标已成功挑战")};
                        F = #arena_f{id = TarRoleId, formation_type = BFormationType, name = TarName, power = Power2} ->
                            case lock_target(TarRoleId) of
                                false ->
                                    {false, ?T("该玩家正忙着其他挑战，请稍后再试")};
                                true ->
                                    try
                                        {AFormationType, AFormationLev, FightPos, FormationArgs} = formation_lib:combat_formation_info(NRole),
                                        dungeon:push_buff(NRole),
                                        BuffAttrs = dungeon:buff_attr(NRole),
                                        AtkGroup0 = combat_lib:gen_fight_objects(NRole, FightPos),
                                        AtkGroup1 =  sprite_tree:gen_fight_object(Role) ++ hallows_lib:gen_fight_object(Role, maps:get(hallows_id, FormationArgs, 0)) ++ [combat_lib:add_base_attr(FO, BuffAttrs) || FO <- AtkGroup0],
                                        case gen_def_fight_objects(NRole, F) of
                                            {false, Reason} ->
                                                unlock_target(TarRoleId),
                                                {false, Reason};
                                            {ok, DefGroup, SpriteLev, Sprites} ->
                                                case role_misc:check_cd(arena_combat, 1000) of
                                                    false ->
                                                        unlock_target(TarRoleId),
                                                        {false, ?T("操作过频繁")};
                                                    _ ->
                                                        AtkGroup = combat_attr:calc(AtkGroup1, ?COMBAT_TYPE_ARENA, Role),
                                                        ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{formation_type => AFormationType, rank => arena_lib:role_rank(Role#role.id)}),
                                                        ReplayInfo = replay_hall:convert(ReplayInfo0, b, F, #{formation_type=>BFormationType,
                                                            rank => arena_lib:role_rank(TarRoleId), sprite_lev => SpriteLev, sprites => Sprites}),
                                                        IsSkip = util:if_true(can_skip_combat(Role) =:= true, 1, 0),
                                                        UseSprite = case sprite_tree:get_skills_by_type(Role, ?FORMATION_SYS_TYPE_CHAPTER) of
                                                                        [_|_] -> ?true;
                                                                        _ -> ?false
                                                                    end,
                                                        Args = #{on_role_combat_end => {?MODULE, combat_over, [{F, UseSprite}]}, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, 1}], ext_args => [{is_show_panel, false}, {cli_ext_args, [IsSkip]}], target_role_name => TarName, replay_info => ReplayInfo, attack_power => Power, defend_power => Power2},
                                                        case IsAuto =:= ?true of
                                                            true ->
                                                                case can_skip_combat(NRole) of
                                                                    true ->
                                                                        {ok, CRole0} = role_convert:do(combat_role, NRole),
                                                                        CRole = CRole0#combat_role{conn_pid = 0, watching = ?false, is_auto = true},
                                                                        NewArgs = Args#{combat_role => CRole, is_robot => IsAuto},
                                                                        case combat_lib:start_combat(NRole, ?COMBAT_TYPE_ARENA, AtkGroup, [DefGroup], NewArgs) of
                                                                            {false, Reason} ->
                                                                                unlock_target(TarRoleId),
                                                                                {false, Reason};
                                                                            {ok, ComPid} ->
                                                                                %% NRole = formation:init_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
                                                                                NewRole = role_trigger:fire(#evt_arena_fight{}, NRole),
                                                                                log:log_gain(Loss, Role, NewRole, ?log_arena, ?T("竞技场挑战消耗")),
                                                                                lock_pid(TarRoleId, ComPid),
                                                                                {ok, NewRole}
                                                                        end;
                                                                    {false, Reason} ->
                                                                        unlock_target(TarRoleId),
                                                                        {false, Reason};
                                                                    _ ->
                                                                        unlock_target(TarRoleId),
                                                                        {false, ?T("进入战斗失败")}
                                                                end;
                                                            _ ->
                                                                case combat_lib:start_combat(NRole, ?COMBAT_TYPE_ARENA, AtkGroup, [DefGroup], Args) of
                                                                    {false, Reason} ->
                                                                        unlock_target(TarRoleId),
                                                                        {false, Reason};
                                                                    {ok, ComPid} ->
                                                                        %% NRole = formation:init_sys_formation(Role, ?FORMATION_SYS_TYPE_ARENA),
                                                                        NewRole = role_trigger:fire(#evt_arena_fight{}, NRole),
                                                                        log:log_gain(Loss, Role, NewRole, ?log_arena, ?T("竞技场挑战消耗")),
                                                                        lock_pid(TarRoleId, ComPid),
                                                                        {ok, NewRole}
                                                                end
                                                        end
                                                end
                                        end
                                    catch
                                        X:E ->
                                            ?ERR("~ts击杀目标出错:~w:~w", [Role#role.name, X, E]),
                                            unlock_target(TarRoleId),
                                            {false, ?T("进攻失败")}
                                    end
                            end;
                        _ ->
                            {false, ?T("目标不在列表中")}
                    end
            end
    end.
gen_def_fight_objects(Role, #arena_f{id = TarRoleId, robot_id = RobotId, power = Power, pos_info = PosInfo}) when RobotId > 0 ->
    %%  RatioList = [{Id,Ratio} || #arena_f_pos{pos = Id, attr_ratio = Ratio} <- PosInfo],
    %% {ok, robot:gen_fight_objects(Role, RobotId, #{ratio_list => RatioList, max_num => length(PosInfo)}, TarRoleId)};
    {ok, robot:gen_fight_objects(Role, RobotId, #{power => Power div length(PosInfo), max_num => length(PosInfo)}, TarRoleId), 0, []};
gen_def_fight_objects(Role, AF = #arena_f{id = TarRoleId, pos_info = PosInfo, formation_lev = HallowsId}) ->
    case role_robot:get_role(TarRoleId) of 
        {ok, Robot = #role_robot{}} ->
            {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Robot, ?FORMATION_SYS_TYPE_ARENA),
            FOList0 = sprite_tree:gen_fight_object_type(Robot, ?FORMATION_SYS_TYPE_ARENA) ++ hallows_lib:gen_fight_object(Robot, HallowsId) ++ [gen_fight_object_(P, AF, Robot, Role) || P = #arena_f_pos{pos = Pos} <- PosInfo, Pos >= 1, Pos =< 5],
            FOList = combat_attr:calc(FOList0, ?COMBAT_TYPE_ARENA, Robot),
            {ok, FOList, SpriteLev, Sprites};
        _ ->
            {false, ?T("获取对方数据失败")}
    end.
gen_fight_object_(#arena_f_pos{pos = Pos, id = PId, bid = Bid, lev = Lev, star = Star, quality = Quality, speed = Speed, atk = Atk, def = Def, hp = Hp, break_lev = BreakLev}, #arena_f{formation_type = FormationType}, Robot = #role_robot{id = RoleId, partners = Partners, name = Name}, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    P = #partner{all_attr = AllAttr} = 
    case lists:keyfind(PId, #partner.id, Partners) of 
        P0 = #partner{} -> P0;
        _ ->
            ?INFO("玩家[~ts]伙伴已不存在:~w", [Name, Bid]),
            BaseData = #partner_base_data{} = partner_data:get_base(Bid),
            P0 = partner:init_partner(Role, BaseData, PId),
            partner_lib:calc_attr(Role, P0#partner{lev = Lev, star = Star, quality = Quality, break_lev = BreakLev})
    end,
    P1 = P#partner{all_attr = AllAttr#attr{speed = Speed, atk = Atk, def = Def, hp = Hp, hp_max = Hp}, lev = Lev, star = Star, quality = Quality, break_lev = BreakLev},
    FO1 = partner_lib:gen_fight_object(Robot, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.

%% @doc 加锁处理
lock_target({_, <<>>}) -> true;
lock_target(RoleId) ->
    sys_env:lock_pid({arena_pk, RoleId}).

%% 绑定pid锁
lock_pid({_, <<>>}, _Pid) -> true;
lock_pid(RoleId, Pid) ->
    ets:insert(game_lock, {{arena_pk, RoleId}, Pid}).

%% 解锁处理
unlock_target({_, <<>>}) -> true;
unlock_target(RoleId) ->
    sys_env:unlock({arena_pk, RoleId}).

%% @doc 战斗结束处理
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}, list()}.
combat_over(Role = #role{id = RoleId, m_sprite_tree = #m_sprite_tree{sprites = Sprites}, m_arena = MArena = #m_arena{season_ref_time = OldEndTime, can_combat_num = CanCombatNum, had_combat_num = HadCombatNum, acc_combat_num = AccCombatNum, cont_win = ContWin}},
    CombatResult = #combat_result{replay_id = ReplayId, result = Result = ?COMBAT_RESULT_WIN, hurt_statistics = HurtStatistics, a_stat_info = AStat}, #combat{target_role_name = TargetName, round = Round}, {F = #arena_f{idx = Idx, id = TarRoleId, name = TarName, lev = TarLev, face = TarFace, face_update_time = TarFaceUpdateTime, face_file = TarFaceFile}, UseSprite}) ->
    unlock_target(TarRoleId),
%%    #{items := Items} = arena_data:get_ref(Idx),
    DropId = arena_data:get_const(win_drop),
    PartnerBids = [BidT || #{object_bid := BidT} <- AStat],
    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropId),
    AllItems = item_lib:to_cli_items2(DropItems),
    NowScore = arena_lib:role_score(RoleId),
    TarScore = arena_lib:role_score(TarRoleId),
    GetScore = calc_get_score(win, NowScore, TarScore),
    LoseScore = calc_get_score(lose, NowScore, TarScore),
    GL = format:val_to_gain(AllItems, arena_combat),
    case role_gain:do(Role, GL) of
        {ok, Role1} ->
            NewContWin = min(ContWin + 1, HadCombatNum + 1),
            NewScore = NowScore + GetScore,
            NewRefList = match(Role, false, [TarRoleId], NewScore),
            ArenaInfo = sys_env:get(arena_state, #{}),
            SeasonEndTime = maps:get(season_end_time, ArenaInfo, 0),
            Now = date:unixtime(),
            NewRole = case OldEndTime =:= 0 of
                          true ->
                              MArena1 = MArena#m_arena{ref_list = NewRefList, ref_time = Now, can_combat_num = max(0, CanCombatNum-1), season_ref_time = SeasonEndTime, had_combat_num = HadCombatNum + 1, acc_combat_num = AccCombatNum + 1, cont_win = NewContWin},
                              Role2 = Role1#role{m_arena = MArena1},
                              set_reward_timer(Role2);
                          _ ->
                              case SeasonEndTime > OldEndTime of
                                  true ->
                                      ?INFO("~ts在竞技场挑战结算时重置宝箱", [Role#role.name]),
                                      MArena1 = MArena#m_arena{ref_list = NewRefList, ref_time = Now, can_combat_num = max(0, CanCombatNum-1), season_ref_time = SeasonEndTime, had_combat_num = 1, acc_combat_num = AccCombatNum + 1, cont_win = NewContWin, season_reward = []},
                                      Role2 = Role1#role{m_arena = MArena1},
                                      set_reward_timer(Role2);
                                  _ ->
                                      MArena1 = MArena#m_arena{ref_list = NewRefList, ref_time = Now, can_combat_num = max(0, CanCombatNum-1), season_ref_time = SeasonEndTime, had_combat_num = HadCombatNum + 1, acc_combat_num = AccCombatNum + 1, cont_win = NewContWin},
                                      Role2 = Role1#role{m_arena = MArena1},
                                      Role2
                              end
                      end,
            NewTarScore = max(TarScore + LoseScore, arena_data:get_const(min_score)),
            ScoreData = arena_data:get_score(NewScore),
            SpriteList = [Sprite || {_, Sprite} <- Sprites],
            {ok, NewRole1} = holiday_lucky_dog_lib:fire(NewRole, evt_arena_fight_result, 0),
            NewRole2 = var:set_var(NewRole1, other, ?var_other_arena_win_count, var:get_var(NewRole1, other, ?var_other_arena_win_count, 0) + 1),
            NewRole3 = gift_trigger:fire(NewRole2, arena_victory_count, []),
            NRole = role_trigger:fire([#evt_arena_fight_result{result = Result, use_sprite = UseSprite}, #evt_arena_score{score = NewScore}, #evt_arena_score2{score = NewScore}, #evt_arena_score_lev{score_lev = maps:get(index,ScoreData,1)}, #evt_arena_use_partner{bids = PartnerBids, result = Result}, #evt_arena_use_sprite{bids = SpriteList, result = Result}], NewRole3),
            {ok, AR} = role_convert:do(arena_role, NRole),
            NewAR = AR#arena_role{score = NewScore},
            catch role_weekly_mgr:info({arena_score, RoleId, NewScore}),
            log:log_gain(GL, Role, NRole, ?log_arena, util:fbin("挑战奖励num:~w", [HadCombatNum])),
            arena_mgr:update_role(NewAR, GetScore),
            arena_mgr:update_role(TarRoleId, LoseScore),
            push_list(NRole, 1),
            push(NRole),
            push_season_reward(NRole),
            sys_conn:pack_send(20210, {?COMBAT_RESULT_WIN, NewScore, GetScore, AllItems, TarName, TarLev, TarFace, TarFaceUpdateTime, TarFaceFile, NewTarScore, LoseScore, TargetName, HurtStatistics, ReplayId}),
            log(Role, CombatResult, F, GetScore, LoseScore),
            log:save(join, {NRole, ?LS("功能玩法"), ?LS("竞技场")}),
            log:save(pvp, {NRole, ?LS("竞技场"), Round, 1, 1, GetScore, maps:get(name,ScoreData,<<>>), NewScore, util:fbin("~w,~s,~ts,idx=~w", [element(1,TarRoleId),element(2,TarRoleId),TarName,Idx])}),
            if
                NewContWin rem 5 =:= 0 ->
                    notice:broadcast(rumor_left_top, color:msg(?T("天啦噜！冒险者~ts今日在竞技场中取得了~ts连胜，谁来阻止他！~ts"), [Role, {orange, NewContWin}, {href, {?click_type_arena, green, [], ?T("【我要挑战】")}}]));
                true -> pass
            end,
            drop_lib:drop_notice(NoticeMsg),
            sky_ladder:push_combat_num(NRole),
            ?DEBUG("~ts胜利获得竞技积分:~w tar_lose_score:~w", [Role#role.name, GetScore, LoseScore]),
            {ok, NRole};
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败:~w", [Role#role.id, Role#role.name, {DropId, AllItems}]),
            ok
    end;
combat_over(Role = #role{id = RoleId, m_sprite_tree = #m_sprite_tree{sprites = Sprites}, m_arena = MArena = #m_arena{season_ref_time = OldEndTime, can_combat_num = CanCombatNum, had_combat_num = HadCombatNum, acc_combat_num = AccCombatNum}},
    CombatResult = #combat_result{replay_id = ReplayId, result = Result, hurt_statistics = HurtStatistics, a_stat_info = AStat}, #combat{target_role_name = TargetName, round = Round}, {F = #arena_f{idx = Idx, id = TarRoleId, name = TarName, lev = TarLev, face = TarFace, face_update_time = TarFaceUpdateTime, face_file = TarFaceFile}, UseSprite}) ->
    unlock_target(TarRoleId),
%%    #{items := BaseItems} = arena_data:get_ref(Idx),
%%    Items = item_lib:ratio_items(BaseItems, arena_data:get_const(lose_item_ratio)),
    DropId = arena_data:get_const(lose_drop),
    PartnerBids = [BidT || #{object_bid := BidT} <- AStat],
    {DropItems, _NoticeItems, NoticeMsg} = drop_lib:common_drop_items(Role, DropId),
    AllItems = item_lib:to_cli_items2(DropItems),
    GL = format:val_to_gain(AllItems, arena_combat),
    case role_gain:do(Role, GL) of
        {ok, Role1} ->
            ArenaInfo = sys_env:get(arena_state, #{}),
            SeasonEndTime = maps:get(season_end_time, ArenaInfo, 0),
            NewRole = case OldEndTime =:= 0 of
                          true ->
                              Role2 = Role1#role{m_arena = MArena#m_arena{can_combat_num = max(0, CanCombatNum-1), season_ref_time = SeasonEndTime, had_combat_num = HadCombatNum + 1, acc_combat_num = AccCombatNum + 1, cont_win = 0, buff_id = 0}},
                              set_reward_timer(Role2);
                          _ ->
                              case SeasonEndTime > OldEndTime of
                                  true ->
                                      ?INFO("~ts在竞技场挑战结算时重置宝箱", [Role#role.name]),
                                      Role2 = Role1#role{m_arena = MArena#m_arena{can_combat_num = max(0, CanCombatNum-1), season_ref_time = SeasonEndTime, had_combat_num = 1, acc_combat_num = AccCombatNum + 1, cont_win = 0, season_reward = []}},
                                      set_reward_timer(Role2);
                                  _ ->
                                      Role2 = Role1#role{m_arena = MArena#m_arena{can_combat_num = max(0, CanCombatNum-1), season_ref_time = SeasonEndTime, had_combat_num = HadCombatNum + 1, acc_combat_num = AccCombatNum + 1, cont_win = 0}},
                                      Role2
                              end
                      end,
            SpriteList = [Sprite || {_, Sprite} <- Sprites],
            NRole = role_trigger:fire([#evt_arena_fight_result{result = Result, use_sprite = UseSprite}, #evt_arena_use_partner{bids = PartnerBids, result = Result}, #evt_arena_use_sprite{bids = SpriteList, result = Result}], NewRole),
            log:log_gain(GL, Role, NRole, ?log_arena, util:fbin("挑战失败奖励num:~w", [HadCombatNum])),
            NowScore = arena_lib:role_score(RoleId),
            TarScore = arena_lib:role_score(TarRoleId),
            push(NRole),
            push_season_reward(NRole),
            sys_conn:pack_send(20210, {Result, NowScore, 0, AllItems, TarName, TarLev, TarFace, TarFaceUpdateTime, TarFaceFile, TarScore, 0, TargetName, HurtStatistics, ReplayId}),
            ScoreData = arena_data:get_score(NowScore),
            log(Role, CombatResult, F, 0, 0),
            log:save(join, {NRole, ?LS("功能玩法"), ?LS("竞技场")}),
            log:save(pvp, {NRole, ?LS("竞技场"), Round, 2, 2, 1, maps:get(name,ScoreData,<<>>), NowScore, util:fbin("~w,~s,~ts,idx=~w", [element(1,TarRoleId),element(2,TarRoleId),TarName,Idx])}),
            drop_lib:drop_notice(NoticeMsg),
            {ok, NRole};
        _ ->
            ?ERR("角色Id:~w, 名字:~w, 损益操作失败:~w", [Role#role.id, Role#role.name, {DropId, AllItems}]),
            ok
    end;
combat_over(_Role, _CombatResult, _Combat, _Args) ->
    ?ERR("~ts=战斗结果匹配不到处理方案===>~w", [_Role#role.name, _Args]),
    ok.

%% @doc 日志记录
log(Role = #role{id = RoleId, name = Name, lev = Lev, sex = Sex, face_id = Face, m_avatar = #m_avatar{used = AvatarId}, arena_power = Power}, #combat_result{replay_id = ReplayId, result = Result}, #arena_f{robot_id = RobotId, id = BRoleId, name = BName, lev = BLev, sex = BSex, face = BFace, avatar_id = BAvatarId, power = BPower, face_update_time = BFaceUpdateTime, face_file = BFaceFile}, GetScore, LoseScore) ->
    Now = date:unixtime(),
    Ret = util:if_true(Result =:= ?COMBAT_RESULT_WIN, 1, 2),
    ALog = #arena_pk_log{rid = BRoleId, name = BName, lev = BLev, sex = BSex, face = BFace, avatar_id = BAvatarId, power = BPower, ret = Ret, replay_id = ReplayId, score = GetScore, time = Now, face_update_time = BFaceUpdateTime, face_file = BFaceFile},
    arena_log:async_exec(?MODULE, add_log, [RoleId, ALog]),
    case RobotId of 
        0 ->
            case Result =:= ?COMBAT_RESULT_WIN of 
                true ->
                    var:acc_role_var(BRoleId, other, ?var_role_var_arena_def_lose, 0),
                    role:pack_send(BRoleId, 20223, {1}),
                    role_lib:cast(by_id, BRoleId, {?MODULE, push, []});
                _ -> pass 
            end,
            BRet = util:if_true(Result =:= ?COMBAT_RESULT_WIN, 2, 1),
            {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
            BLog = #arena_pk_log{rid = RoleId, name = Name, lev = Lev, sex = Sex, face = Face, avatar_id = AvatarId, power = Power, type = 2, ret = BRet, replay_id = ReplayId, score = LoseScore, time = Now, face_update_time = FaceUpdateTime, face_file = FaceFile},
            arena_log:async_exec(?MODULE, add_log, [BRoleId, BLog]);
        _ -> skip 
    end;
log(_Role, _CombatResult, _ArenaF, _GetScore, _LoseScore) ->
    ?ERR("角色[~ts]写日志失败 get_score=~w", [_Role#role.name, _GetScore]).

%% 增加日志处理
add_log(RoleId, Log) ->
    combat_replay_mgr:acc_replay_reference(Log#arena_pk_log.replay_id),
    RLog = #arena_role_log{logs = Logs} = arena_lib:get_log(RoleId),
    LogId = case Logs of 
        [#arena_pk_log{id = LogId1} | _] when LogId1 < 100 -> LogId1 + 1;
        _ -> 1
    end,
    {NewLogs, DelLogs} = list_util:split(20, [Log#arena_pk_log{id = LogId} | Logs]),
    [combat_replay_mgr:dec_replay_reference(ReplayId) || #arena_pk_log{replay_id = ReplayId} <- DelLogs],
    NewRLog = RLog#arena_role_log{logs = NewLogs},
    ets:insert(arena_role_log, NewRLog).

del_target_log(RoleId) ->
    case arena_lib:get_log(RoleId) of
        #arena_role_log{logs = [#arena_pk_log{rid = BRoleId} | _]} ->
            BRLog = #arena_role_log{logs = [_ | BNewLogs]} = arena_lib:get_log(BRoleId),
            BNewRLog = BRLog#arena_role_log{logs = BNewLogs},
            ets:insert(arena_role_log, BNewRLog);
        _ -> skip 
    end.

%% @doc 计算获得积分 
calc_get_score(win, Score, BScore) ->
    round(math:pow(max(0, 1000 + BScore - Score) / 100, 1.2) + 6);
calc_get_score(lose, Score, BScore) ->
    -round(math:pow(max(0, 1000 + BScore - Score) / 100, 1.2) + 1).

%% @doc 设置最佳排名
-spec set_best_rank(#role{}, Rank :: integer()) -> {ok, #role{}}.
set_best_rank(Role, Rank) ->
    BestRank = var:get_var(Role, other, ?var_other_arena_best_rank, 0),
    {NRole, NewBestRank} =
        case BestRank =:= 0 orelse Rank < BestRank of
            true ->
                VarRole = var:set_var(Role, other, ?var_other_arena_best_rank, Rank),
                case Rank =:= 1 of
                    true ->
                        notice:broadcast(rumor_left_top, color:msg(?T("~ts在竞技场一路披荆斩棘，终于达到了第1名！~ts"), [Role, {href, {?click_type_arena, green, [], ?T("【我要挑战】")}}]));
                    _ -> skip
                end,
                {VarRole, Rank};
            _ ->
                {Role, BestRank}
        end,
    NewRole = role_trigger:fire(#evt_arena_rank{rank = NewBestRank}, NRole),
    push(NewRole),
    {ok, NewRole}.

%% @doc 领取今天挑战奖励
-spec season_reward(#role{}, Num::pos_integer()) -> {false, binary()} | {ok, #role{}}.
season_reward(Role = #role{m_arena = MArena = #m_arena{season_reward = DayReward, had_combat_num = HadCombatNum}}, Num) when HadCombatNum >= Num ->
    case arena_data:season_num_reward(Num) of
        Items = [_ | _] ->
            case lists:member(Num, DayReward) of
                true ->
                    {false, ?T("该奖励已领取")};
                false ->
                    GL = format:val_to_gain(Items, arena_day_reward),
                    case role_gain:do_notice(Role, GL) of
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {ok, Role1} ->
                            NRole = Role1#role{m_arena = MArena#m_arena{season_reward = [Num | DayReward]}},
                            log:log_gain(GL, Role, NRole, ?log_arena, util:fbin("赛季挑战次数奖励num:~w", [Num])),
                            push_season_reward(NRole),
                            {ok, NRole}
                    end
            end;
        _ ->
            {false, ?T("该宝箱不存在哟")}
    end;
season_reward(_Role, _Num) ->
    {false, ?T("挑战次数未达标")}.

%% @doc 设置阵法
-spec set_formation(#role{}, #formation_sys{}) -> {false, binary()} | {ok, #role{}}.
set_formation(Role, FormationSys) ->
    {ok, Role1} = formation:save_sys_formation(Role, FormationSys),
    {ok, NRole} = role_misc:calc_power(Role1),
    arena_mgr:sync_role(NRole, power),
    {ok, NRole}.

%% 合服宝箱刷新补发
merge_flush(Role = #role{m_arena = MArena = #m_arena{season_reward = SeasonReward, had_combat_num = HadCombatNum}}) ->
    RewardList = arena_data:season_reward_list(),
    Fun = fun(NumId, RewardT) ->
            case HadCombatNum >= NumId andalso not lists:member(NumId, SeasonReward) of
                true ->
                    Items = arena_data:season_num_reward(NumId),
                    item_lib:merge(Items, RewardT);
                _ ->
                    RewardT
            end
        end,
    MailItem = lists:foldl(Fun, [], RewardList),
    NRole =
        case MailItem of
            [_ | _] ->
                {Assets, Items} = format:split_assets_items(MailItem),
                {ok, RoleT} = mail:add(Role, {?T("合服竞技场宝箱补发"), ?T("亲爱的冒险者大人, 以下是您在合服前竞技场中未领取的奖励，请查收"), Assets, Items, ?T("竞技场宝箱"), ?day_s + date:unixtime()}),
                RoleT;
            _ ->
                Role
        end,
    NewRole = NRole#role{m_arena = MArena#m_arena{season_reward = [], had_combat_num = 0, season_ref_time = 0, ref_list = [], cont_win = 0}},
    {ok, NewRole}.
