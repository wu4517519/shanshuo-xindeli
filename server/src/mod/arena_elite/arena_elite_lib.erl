%%----------------------------------------------------
%% 精英赛
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_lib).
-export([
    init/0
    ,init_log/0
    ,login/1
    ,get_info/1
    ,check_open/1
    ,zero_flush/1
    ,get_rival_info/1
    ,push_combat_state/1

    ,save_is_skip/2

    ,match/1
    ,match_over/2

%%    ,push_rank_info/1
    ,push_old_rank_info/5

    ,get_lev_award/2
    ,buy_count/1

    ,get_formation_sys/2
    ,get_sys_formation_power/1
    ,get_sys_formation_star/1
    ,set_formation_sys/3
    ,get_formation_ids/1

    ,get_rank_info/1
    ,get_log/2
    ,push_c_log/3
    ,get_log_info/3

    ,combat/1
    ,auto_combat/1
    ,do_combat2/1
    ,combat_over/4

    ,to_arena_role/2
    ,to_round_log/11
]).
-export([
    gm_set_lev/2
    ,gm_set_score/2
    ,gm_del_rival_info/1
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").
-include("formation.hrl").
-include("hallows.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("guild.hrl").
-include("looks.hrl").
-include("avatar.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("vip.hrl").
-include("trigger.hrl").
-include("replay_hall.hrl").
-include("var.hrl").
-include("sprite.hrl").
-include("guild_skill.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% GM处理
gm_set_lev(Role = #role{m_arena_elite = MA = #m_arena_elite{}}, Lev) ->
    Role#role{m_arena_elite = MA#m_arena_elite{lev = Lev}}.

gm_set_score(Role = #role{m_arena_elite = MA = #m_arena_elite{}}, Score) ->
    Role#role{m_arena_elite = MA#m_arena_elite{score = Score}}.

%% 清除旧对手数据
gm_del_rival_info(Role = #role{m_arena_elite = MArenaElite}) ->
    Role#role{m_arena_elite = MArenaElite#m_arena_elite{rival_info = []}}.

%% @doc 初始化
-spec init() -> #m_arena_elite{}.
init() -> #m_arena_elite{day_combat_count = arena_elite_data:get_constant(match_count), lev_reward = init_arward(1), max_day_buy_count = arena_elite_data:get_constant(buy_count)}.

%% @doc 初始化个人记录
-spec init_log() -> #m_arena_elite{}.
init_log() ->
    [#m_arena_elite_log{
        period = 0
    }].

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_arena_elite = MArenaElite = #m_arena_elite{match_cd_time = EndTime, rival_info = RivalInfos}})->
    %% 匹配累计时间 & 是否匹配中 保存在进程字典即可 没必要永久保存
    put(arena_elite_is_match, ?false),
    Now = date:unixtime(),
    case get_arena_elite_state() of
        {Ts, _TimeOut, open} ->
            Time = max(trunc(Ts/1000), EndTime),
            AccTime1 = max(0, Now - Time),
            AccTime = min(arena_elite_data:get_constant(idle_time_limit), AccTime1),
            put(arena_elite_match_cd_time, AccTime),
            ok;
        _ ->
            put(arena_elite_match_cd_time, 0)
    end,
    case RivalInfos of
        [_ | _] ->
            put(arena_elite_is_in_combat, true),
            case get(arena_elite_to_combat_time) of
                CombatTime when is_integer(CombatTime) andalso CombatTime>= Now ->
                    role:set_ms_timer(arena_elite_to_combat_timer, max(1, CombatTime - Now) * 1000, {?MODULE, auto_combat, []});
                _ ->
                    role:set_ms_timer(arena_elite_to_combat_timer, 5000, {?MODULE, auto_combat, []})
            end;
        _ ->
            ok
    end,
    case check_open(Role) of
        {false, _} -> ok;
        _ ->
            PushRole = to_c_arena_role(Role),
            arena_elite_mgr:info({new_period_update_arena_role, PushRole})
    end,
    NewRivalInfos = [{T, arena_elite_mirror:do_ver(R)} || {T, R} <- RivalInfos],
    {ok, Role#role{m_arena_elite = MArenaElite#m_arena_elite{rival_info = NewRivalInfos}}}.

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_arena_elite = MArenaElite = #m_arena_elite{day_combat_count = OldDayCombatCount, day_buy_count = OldDayBuyCount, last_reset_time = LastResetTime, max_day_buy_count = OldMaxDayBuyCount}}) ->
    Now = date:unixtime(),
    DayDiff = max(1, util:if_true(LastResetTime == 0, 1, date:day_diff(Now, LastResetTime))),  %% 计算上次重置时间和当前时间相差多少天
    MaxLimitCombatCount = arena_elite_data:get_constant(match_count) * ?arena_elite_acc_combat_time_day,
    AddDayCombatCount = util:if_true(OldDayCombatCount >= MaxLimitCombatCount, 0, min(MaxLimitCombatCount - OldDayCombatCount, DayDiff * arena_elite_data:get_constant(match_count))), %% 每天可挑战次数增加的数量，若超过最大值则不增加
    NewDayCombatCount = OldDayCombatCount + AddDayCombatCount,
    RestDayBuyCount = max(0, OldMaxDayBuyCount - OldDayBuyCount),  %% 当天剩余的购买次数
    MaxLimitBuyCount = arena_elite_data:get_constant(buy_count) * ?arena_elite_acc_combat_time_day,
    AddBuyCount = util:if_true(RestDayBuyCount >= MaxLimitBuyCount, 0, min(MaxLimitBuyCount - RestDayBuyCount, DayDiff * arena_elite_data:get_constant(buy_count))),
    NewMaxDayBuyCount = RestDayBuyCount + AddBuyCount,
    NewMArenaElite = MArenaElite#m_arena_elite{
        day_combat_count = NewDayCombatCount       %% 今天剩余挑战次数
        ,day_buy_count = 0          %% 今天已购买挑战次数
        ,frist_ref_time = 0        %% 存储连胜次数
        ,ref_count = 0             %% 今日匹配次数
        ,match_cd_time = 0          %% 匹配CD结束时间戳
        ,last_reset_time = Now      %% 上次刷新时间
        ,max_day_buy_count = NewMaxDayBuyCount  %% 今日可最大购买次数
    },
%%    erase(arena_elite_is_match),
%%    erase(arena_elite_match_cd_time),
    NewRole = Role#role{m_arena_elite = NewMArenaElite},
    get_info(NewRole).

%% @doc 请求精英赛是否开战
-spec push_combat_state(#role{}) -> {ok, #role{}}.
push_combat_state(Role) ->
    case get_arena_elite_state() of
        {Ts, TimeOut, State} ->
            PushState = util:if_true(State == open, ?true, ?false),
            sys_conn:pack_send(24905, {PushState, max(0, (Ts+TimeOut - date:unixtime(ms)) div 1000)});
        _ ->
            ok
    end,
    {ok, Role}.

%% @doc 请求精英赛是否开战
-spec save_is_skip(#role{}, Type::integer()) -> {ok, #role{}}.
save_is_skip(Role = #role{m_arena_elite = MA}, Type) ->
    case Type == ?false orelse Type == ?true of
        true ->
            NewMA = MA#m_arena_elite{is_skip = Type},
            {ok, Role#role{m_arena_elite = NewMA}};
        _ ->
            {ok, Role}
    end.

%% @doc 请求精英赛信息
-spec get_info(#role{}) -> {ok, #role{}}.
get_info(Role = #role{id = RoleId, m_arena_elite_war_order = #m_arena_elite_war_order{rmb_status = RmbStatus}, m_arena_elite = #m_arena_elite{lev = Lev, score = Score, match_cd_time = MatchCdTime, period = Period, lev_reward = Rewards,
    day_combat_count = DayComCount, day_buy_count = DayBuyCount, promoted_info = PromotedInfo, max_day_buy_count = MaxDayBuyCount, is_skip = IsSkip}}) ->
    case check_open(Role) of
        {ok, StateName, Ts, TimeOut, Period} ->         %% 赛季周期相同
            IsKing = get_is_king(Role),
            State =  case StateName of
                        first_routine -> 1;
                        second_routine -> 2;
                        second_king -> 3;
                        _ -> 0
                    end,
            NewRole = arena_elite_war_order:init_war_order(Role),   %% 初始化段位赛战令
            StartTime = sys_env:get(arena_elite_state_start_time, 0),
            EndTime = StartTime + ?day_s(arena_elite_data:get_constant(first_routine) + arena_elite_data:get_constant(second_routine) + arena_elite_data:get_constant(second_king)),
            ZoneId = arena_elite_mgr:get_zid(RoleId),
            Rank = arena_elite_mgr:get_role_ranks(RoleId, ZoneId),
%%            ZoneId = util:if_true(Period == 1, 1, arena_elite_mgr:get_zid(RoleId)),
            case StateName == idle of
                true ->
                    sys_conn:pack_send(24900, {Lev, Score, DayComCount, DayBuyCount, MatchCdTime, Rank, IsKing, PromotedInfo, State, Period, 0, 0, max(0, (Ts+TimeOut - date:unixtime(ms)) div 1000), Rewards, ZoneId, MaxDayBuyCount, IsSkip, RmbStatus});
                _ ->
                    sys_conn:pack_send(24900, {Lev, Score, DayComCount, DayBuyCount, MatchCdTime, Rank, IsKing, PromotedInfo, State, Period, StartTime, EndTime, max(0, (Ts+TimeOut - date:unixtime(ms)) div 1000), Rewards, ZoneId, MaxDayBuyCount, IsSkip, RmbStatus})
            end,
%%            sys_conn:pack_send(24900, {Lev, Score, DayComCount, DayBuyCount, MatchCdTime, Rank, IsKing, PromotedInfo, State, Period, StartTime, EndTime, max(0, (Ts+TimeOut - date:unixtime(ms)) div 1000), Rewards}),
            {ok, NewRole};
        {ok, _StateName, _Ts, _TimeOut, NewPeriod} ->      %% 开启新赛季
            NewRole = init_new_period(Role, NewPeriod),
            NewRole1 = arena_elite_war_order:init_war_order(NewRole),   %% 初始化段位赛战令
            PushRole = to_c_arena_role(NewRole),
            arena_elite_mgr:info({new_period_update_arena_role, PushRole}),
            role:redirect(self(), 24920, {1}),
            role:redirect(self(), 24920, {2}),
            get_info(NewRole1);
        {false, _Msg} ->
%%            notice:alert(Msg),
            {ok, Role}
    end.

get_is_king(R) ->
    case arena_elite_mgr:check_is_king(R) of
        true ->
            ?true;
        _ ->
            ?false
    end.

%% @doc 请求对手信息
-spec get_rival_info(#role{}) -> {ok, #role{}}.
get_rival_info(#role{m_arena_elite = #m_arena_elite{day_combat_count = DayCombatCount, match_cd_time = MatchCDTime, rival_info = RivalInfo}}) ->
    ToCombatTime = util:get(arena_elite_to_combat_time, 0),
    sys_conn:pack_send(24901, {max(0, DayCombatCount), MatchCDTime, ToCombatTime, util:get(arena_elite_is_match, ?false), RivalInfo}).

%% @doc 请求匹配对手
-spec match(#role{}) -> ok | {false, binary()}.
match(Role = #role{id = RoleId = {Rid, _}, pid = RolePId, arena_elite_power = ArenaElitePower, arena_elite_max_star = AllStar, m_arena_elite = #m_arena_elite{last_combat_id = LastId, log = Log, lev = Lev, score = Score}}) ->
    case check_can_match(Role) of
        {false, Msg} ->
            notice:alert(Msg),
            get_rival_info(Role),
            ok;
        {ok, Period} ->
            IsKing = get_is_king(Role),
            PusScore = arena_elite_data:get_all_score(Lev) + Score,
            put(arena_elite_is_match, ?true),
            WinRio = get_win_rio(Period, Log, IsKing),
            MatchPowerT = PusScore * arena_elite_data:get_constant(strength_var1) +
                (ArenaElitePower * arena_elite_data:get_constant(strength_var2) * WinRio) * min(AllStar, ?m_arena_elite_max_star)/arena_elite_data:get_constant(strength_var3),
            ?DEBUG("===玩家战力:~w", [{MatchPowerT, IsKing, WinRio}]),
            MinMatchPowerT = util:ceil(MatchPowerT * 0.98),
            MaxMatchPowerT = util:ceil(MatchPowerT * 1.02),
            MatchPower = util:rand(MinMatchPowerT, MaxMatchPowerT),

            arena_elite_match_mgr:cast(Rid, {RolePId, MatchPower, Lev, PusScore, RoleId, IsKing, 1, LastId})
    end.
get_match_power(Period, Log, IsKing, PusScore, ArenaElitePower, AllStar) ->
    WinRio = get_win_rio(Period, Log, IsKing),
    PusScore * arena_elite_data:get_constant(strength_var1) +  (ArenaElitePower * arena_elite_data:get_constant(strength_var2) * WinRio)  * min(AllStar, ?m_arena_elite_max_star)/arena_elite_data:get_constant(strength_var3).

get_win_rio(Period, Log, IsKing) ->
    LimitCount = arena_elite_data:get_constant(non_count_winrate_battle), %% 8
    InitRio = arena_elite_data:get_constant(initial_win_rate) * 0.001,
    LastCount = arena_elite_data:get_constant(last_battle_num_select), %% 16
    case lists:keyfind(Period, #m_arena_elite_log.period, Log) of
        #m_arena_elite_log{combat_all_count1 = AllCountT} when IsKing == ?false andalso AllCountT =< LimitCount -> InitRio;
        #m_arena_elite_log{combat_all_count2 = AllCountT} when IsKing == ?true andalso AllCountT =< LimitCount -> InitRio;
        #m_arena_elite_log{combat_all_count1 = AllCountT, extra = Extra} when IsKing == ?false ->
            FiveResult = list_util:keyfind(?arena_elite_extra_data_five_result_nomal, Extra, []),
%%            case length(FiveResult) < LastCount of
%%                true -> InitRio;
%%                _ ->
                    {FiveResults, _} = list_util:split(LastCount, FiveResult),
                    WinCount = max(1, length([Result || Result <- FiveResults, Result== ?COMBAT_RESULT_WIN])),
                    WinCount/LastCount;
%%            end;
        #m_arena_elite_log{combat_all_count2 = AllCountT, extra = Extra} ->
            FiveResult = list_util:keyfind(?arena_elite_extra_data_five_result_king, Extra, []),
%%            case length(FiveResult) < LastCount of
%%                true -> InitRio;
%%                _ ->
                    {FiveResults, _} = list_util:split(LastCount, FiveResult),
                    WinCount = max(1, length([Result || Result <- FiveResults, Result== ?COMBAT_RESULT_WIN])),
                    WinCount/LastCount;
%%            end;
        _ ->
            InitRio
    end.

check_can_match(Role = #role{m_arena_elite = #m_arena_elite{rival_info = [_ | _]}}) ->
    get_rival_info(Role),
    {false, ?T("已有对手")};
check_can_match(Role = #role{m_arena_elite = #m_arena_elite{match_cd_time = CdTime, day_combat_count = DayCombatCount}}) ->
    IsMatch = util:get(arena_elite_is_match, ?false),
    Type = case get_is_king(Role) of
               ?true -> ?m_arena_elite_defens_king;
               _ -> ?m_arena_elite_defens_normal
           end,
    case get_formation_sys(Role, Type) of
        {ok, _, []} ->
            {false, ?T("未布阵，不能匹配")};
        _ ->
            case check_combat(Role) of
                {false, Msg} ->
                    {false, Msg};
                _ when IsMatch == ?true ->
                    {false, ?T("正在匹配中...")};
                {ok, Period} ->
                    Now = date:unixtime(),
                    case Now < CdTime of
                        true ->
                            {false, ?T("匹配冷却时间未结束")};
                        _ when DayCombatCount > 0 ->
                            {ok, Period};
                        _ ->
                            {false, ?T("匹配次数不足")}
                    end
            end
    end.

match_over(Role = #role{pid = RolePId, id = RoleId = {Rid, _}, arena_elite_power = ArenaElitePower, arena_elite_max_star = Star,
    m_arena_elite = MArenaElite = #m_arena_elite{is_skip = IsSkip, last_combat_id = LastId, log = Log, period = Period, match_cd_time = OldCdTimeT, day_combat_count = DayCount, lev = Lev, score = Score, ref_count = RefCount}}, {TarRoleId, TarPower, TarScore, TarLev, AvatarId}) ->
    IsKing = get_is_king(Role),
    case to_arena_role(TarRoleId, IsKing) of
        ArenaRoleT = #arena_elite_role{} ->
            ArenaRole = ArenaRoleT#arena_elite_role{
                score = TarScore
                ,elite_lev = TarLev
                ,look_id = AvatarId
                ,power = TarPower
            },
            NewRefCount = RefCount + 1,
            Now = date:unixtime(),

%%            {Ts, _TimeOut, open} = get_arena_elite_state(),
            {Ts, _TimeOut, _} = get_arena_elite_state(),
            OldCdTime = max(trunc(Ts/1000), OldCdTimeT),

            AccTime = min(arena_elite_data:get_constant(idle_time_limit), max(0, util:get(arena_elite_match_cd_time, 0) + Now - OldCdTime)),
            CdTime = arena_elite_data:get_cd_time(NewRefCount),
            NewAccTime = max(0, AccTime - CdTime),
            put(arena_elite_match_cd_time, NewAccTime),
            RefCdTime = Now + max(0, CdTime - AccTime),

            NewMArenaElite = MArenaElite#m_arena_elite{ref_count = NewRefCount, last_combat_id = TarRoleId, day_combat_count = DayCount - 1, match_cd_time = RefCdTime, rival_info = [{Now + ?day_s, ArenaRole}]},
            NewRole = Role#role{m_arena_elite = NewMArenaElite},
            AfterTime = util:if_true(IsSkip == ?true, arena_elite_data:get_constant(skip_after_time), arena_elite_data:get_constant(no_skip_after_time)),
            put(arena_elite_is_match, ?false),
            put(arena_elite_to_combat_time, Now+AfterTime),
            put(arena_elite_is_in_combat, true),
            role:set_ms_timer(arena_elite_to_combat_timer, AfterTime * 1000, {?MODULE, auto_combat, []}),
            get_rival_info(NewRole),
            case IsKing == ?true of
                true -> log:save(join, {NewRole, ?LS("功能玩法"), ?LS("段位赛-王者赛")});
                _ -> log:save(join, {NewRole, ?LS("功能玩法"), ?LS("段位赛-常规赛")})
            end,
            {ok, NewRole};
        _Err ->
            ?ERR("~ts找不到机器人数据~w err=~w", [Role#role.name, TarRoleId, _Err]),
            PusScore = arena_elite_data:get_all_score(Lev) + Score,
            MatchPower = get_match_power(Period, Log, IsKing, PusScore, ArenaElitePower, Star),
            arena_elite_match_mgr:cast(Rid, {arena_elite, RolePId, MatchPower, Lev, PusScore, RoleId, IsKing, 1, LastId}),
            {ok, Role}
    end;
match_over(Role = #role{pid = RolePId, id = RoleId = {Rid, _}, arena_elite_power = ArenaElitePower, arena_elite_max_star = Star,
    m_arena_elite = #m_arena_elite{last_combat_id = LastId, log = Log, period = Period, lev = Lev, score = Score}}, false) ->
    ?ERR("~ts找不到对手 在本服重新匹配", [Role#role.name]),
    IsKing = get_is_king(Role),
    PusScore = arena_elite_data:get_all_score(Lev) + Score,
    MatchPower = get_match_power(Period, Log, IsKing, PusScore, ArenaElitePower, Star),
    arena_elite_match_mgr:cast(Rid, {arena_elite, RolePId, MatchPower, Lev, PusScore, RoleId, IsKing, 1, LastId}),
    {ok, Role};
match_over(Role, _) ->
    ?ERR("~ts找不到对手", [Role#role.name]),
    notice:alert(?T("找不到对手")),
    put(arena_elite_is_match, ?false),
    get_rival_info(Role),
    {ok, Role}.
to_arena_role(R = #role_robot{face_update_time = FaceUpdateTime, face_file = FaceFile, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr, break_lev = SpriteBreak}, partners = PList, arena_elite_manifesto = Manifesto, m_guild_skill = #m_guild_skill{break_groups = BreakGroup}}, IsKing) ->
    SpriteFormationType = util:if_true(IsKing == ?true, ?FORMATION_SYS_TYPE_ARENA_ELITE_KING, ?FORMATION_SYS_TYPE_ARENA_ELITE_NORMAL),
    {_, _, NormalDefens} = get_formation_sys(R, ?m_arena_elite_defens_normal),
    {_, _, KingDefens} = get_formation_sys(R, ?m_arena_elite_defens_king),
    Fun = fun({Order, FormationType, PosInfo, HallowsId}, Acc) ->
        case [P || P <- PosInfo, lists:keymember(P#formation_pos.id, #partner.id, PList)] of
            [] -> Acc;
            NewPosInfo ->
                {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, SpriteFormationType, Order),
                DefenseT = [to_arena_elite_partner(Pos, lists:keyfind(PartnerId, #partner.id, PList)) || #formation_pos{pos = Pos, id = PartnerId} <- NewPosInfo],
                {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(R, HallowsId),
                HallowRefine = hallows_lib:get_hallows_refine(R, HallowsId),
                Extra = [{?arena_elite_rival_defense_hallows_refine, HallowRefine}, {?arena_elite_rival_defense_sprite_info, {SpriteLev, SpriteBreak, SpriteAttr, Sprites}}],
                Type =
                #arena_elite_rival_defense{
                    order = Order,
                    formation_type = FormationType,
                    hallows_id = HallowsId,
                    hallows_lev = HallowsLev,
                    hallows_skill_lev = HallowsSkillLev,
                    partner_infos = DefenseT,
                    hallows_look_id = HallowsLookId,
                    hallows_all_look_ids = HallowsLookIds,
                    hallows_lucky = HallowsLucky,
                    hallows_seal = HallowsSeal,
                    extra = Extra
                },
                [Type|Acc]
        end
          end,
    NormalDefens2 = lists:foldl(Fun, [], NormalDefens),
    KingDefens2 = lists:foldl(Fun, [], KingDefens),
    if
        NormalDefens2 == [], IsKing == ?false ->
            {false, ?T("没有该对手阵法数据")};
        KingDefens2 == [], IsKing == ?true ->
            {false, ?T("没有该对手阵法数据1")};
        true ->
            {NormalDefens3, KingDefens3} =
                if
                    NormalDefens2 == [], KingDefens2 =/= []->
                        [F | _] = KingDefens2,
                        {[F#arena_elite_rival_defense{order = 1}], KingDefens2};
                    NormalDefens2 =/= [], KingDefens2 == []->
                        {NormalDefens2, NormalDefens2};
                    true ->
                        {NormalDefens2, KingDefens2}
                end,
            Defense = [{?m_arena_elite_defens_normal, NormalDefens3}, {?m_arena_elite_defens_king, KingDefens3}],
            #arena_elite_role{
                id = R#role_robot.id
                ,name = R#role_robot.name
                ,lev = R#role_robot.lev
                ,sex = R#role_robot.sex
                ,gid = R#role_robot.gid
                ,gname = R#role_robot.gname
                ,face = R#role_robot.face_id
                ,face_update_time = FaceUpdateTime
                ,face_file = FaceFile
                ,break_groups = BreakGroup
                ,defense = Defense
                ,manifesto = Manifesto
            }
    end;
to_arena_role(TarRoleId, IsKing) ->
    case cluster_lib:call(element(2, TarRoleId), arena_elite_mirror, get_mirror, [TarRoleId]) of
        R = #arena_elite_role{defense = Defense} ->
            NormalDefens = list_util:keyfind(?m_arena_elite_defens_normal, Defense, []),
            KingDefens = list_util:keyfind(?m_arena_elite_defens_king, Defense, []),
            {NormalDefens2, KingDefens2} =
                if
                    NormalDefens == [], KingDefens =/= []->
                        [F | _] = KingDefens,
                        {[F#arena_elite_rival_defense{order = 1}], KingDefens};
                    NormalDefens =/= [], KingDefens == []->
                        {NormalDefens, NormalDefens};
                    true ->
                        {NormalDefens, KingDefens}
                end,
            Defense2 = [{?m_arena_elite_defens_normal, NormalDefens2}, {?m_arena_elite_defens_king, KingDefens2}],
            R#arena_elite_role{defense = Defense2};
        _ ->
            case role_robot:get_role(TarRoleId) of
                {ok, Robot} ->
                    to_arena_role(Robot, IsKing);
                _Err ->
                    ?ERR("找不到机器人数据~w err=~w", [TarRoleId, _Err]),
                    {false, ?T("找不到该对手")}
            end
    end.
to_arena_elite_partner(Pos, P = #partner{all_attr = Attr, set_skills = SetSkills, resonate_lev = ResonateLev}) ->
    #arena_partners_info{
        pos = Pos
        ,id = P#partner.id
        ,bid = P#partner.bid
        ,lev = P#partner.lev
        ,star = P#partner.star
        ,break_lev = P#partner.break_lev
        ,power = P#partner.power
        ,attr = Attr
        ,set_skill = SetSkills
        ,extra = [{?FIGHT_OBJECT_EXTRA_SKIN, P#partner.use_skin}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}]
    }.

%% @doc 自动战斗
-spec auto_combat(#role{}) -> {ok, #role{}}.
auto_combat(Role) ->
    case combat_lib:combat_pid(Role, ?COMBAT_TYPE_ARENA_ELITE) of
        {_CombatType, _CombatPid} ->
            notice:alert(?T("已在战斗中")),
            ok;
        false ->
            case get(arena_elite_is_in_combat) of
                true ->
                    case combat(Role) of
                        {false, Msg} ->
                            notice:alert(Msg),
                            ok;
                        {ok, NRole} ->
                            erase(arena_elite_is_in_combat),
                            role:unset_timer(arena_elite_to_combat_timer),
                            {ok, NRole}
                    end;
                _ ->
                    notice:alert(?T("不能重复进战斗")),
                    ok
            end;
        _ -> ok
    end.

%% @doc 定时进战斗
do_combat2(Role) ->
    case erase(arena_elite_do_combat_timer) of
        undefined -> skip;
        Timer -> erlang:cancel_timer(Timer)
    end,
    case erase(arena_elite_do_combat_arge) of
        {CombatType, Type, Round, ARound, BRound, MaxPower, TarScore, AStatInfo, BStatInfo} ->
            case do_combat(Role, CombatType, Type, Round, ARound, BRound, MaxPower, TarScore, AStatInfo, BStatInfo) of
                {ok, NRole} ->
                    {ok, NRole};
                _ERR ->
                    ?ERR("[~ts]进战斗失败~w", [Role#role.name, _ERR]),
                    ok
            end;
        _Err ->
            ok
    end.

%% @doc 挑战对手
-spec combat(#role{}) -> {ok, #role{}} | {false, binary()}.
combat(#role{m_arena_elite = #m_arena_elite{rival_info = []}}) ->
    {false, ?T("未匹配到对手")};
combat(Role = #role{arena_elite_power = MaxPower, m_arena_elite = #m_arena_elite{rival_info = [{_, #arena_elite_role{score = TarScore}}]}}) ->
    case check_combat(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            IsKing = get_is_king(Role),
            CombatType = util:if_true(IsKing == ?true, ?COMBAT_TYPE_ARENA_ELITE_KING, ?COMBAT_TYPE_ARENA_ELITE),
            Type = util:if_true(IsKing == ?true, ?m_arena_elite_defens_king, ?m_arena_elite_defens_normal),
            Round = 1,
            do_combat(Role, CombatType, Type, Round, Round, Round, MaxPower, TarScore, [], [])
    end.
do_combat(Role, CombatType, _Type, Round, _ARound, _BRound, MaxPower, TarScore, _AStatInfo, _BStatInfo) when Round > 3 ->
    ?DEBUG("do_combat==~ts====~w", [Role#role.name, Round]),
    do_combat_over(Role, CombatType, TarScore, MaxPower);
do_combat(RoleT = #role{combat_type_list = CombatTypeList, m_arena_elite = #m_arena_elite{lev = ArenaLev, rival_info = [{_, ArenaRole = #arena_elite_role{id = TarId, manifesto = Manifesto, power = TarPower, name = TarName}}]}},
    CombatType, Type, Round, ARound, BRound, MaxPower, TarScore, AStatInfo, BStatInfo) ->
    Role = util:if_true(Round == 1, RoleT, RoleT#role{combat_pid = 0, combat_type_list = lists:keydelete(CombatType, 1, CombatTypeList)}),
    ?DEBUG("do_combat==~ts====~w ~w", [Role#role.name, Round, CombatType]),
    {_, _, AtkLists} = get_formation_sys(Role, Type),

    {FormationType, AtkGroup0} =
    case lists:keyfind(ARound, 1, AtkLists) of
        {ARound, FormationTypeT, PosInfo, HallowsId} ->
            FightPos = formation_lib:gen_fight_pos(PosInfo, FormationTypeT),
            AtkGroup0T = combat_lib:gen_fight_objects(Role, FightPos),
            {FormationTypeT, hallows_lib:gen_fight_object(Role, HallowsId) ++ [FO || FO <- AtkGroup0T]};
        _ ->
            {1, []}
    end,
    APartnerHp = merge_partner_hp(AStatInfo, []),
    AtkGroup = combat_lib:init_fight_object_hp(AtkGroup0, APartnerHp),

    {BFormationType, DefendList0, SpriteLev, Sprites} = to_fight_defends(Role, ArenaRole, Type, BRound),
    BPartnerHp = merge_partner_hp(BStatInfo, []),
    DefendList = combat_lib:init_fight_object_hp(DefendList0, BPartnerHp),

    {WinCount, LoseCount} = util:get(arena_elite_win_count, {0, 0}),
    SpriteFormationType = util:if_true(CombatType == ?COMBAT_TYPE_ARENA_ELITE, ?FORMATION_SYS_TYPE_ARENA_ELITE_NORMAL, ?FORMATION_SYS_TYPE_ARENA_ELITE_KING),

    {MySpriteLev, MySprites} = sprite_tree:get_sprite_lev(Role, SpriteFormationType, ARound),

    case DefendList == [] of
        true when CombatType == ?COMBAT_TYPE_ARENA_ELITE ->
            {false, ?T("没有布阵, 无法战斗1")};
        true ->
            put(arena_elite_win_count, {WinCount + 1, LoseCount}),
            case WinCount >= 1 of
                true ->
                    do_combat_over(Role, CombatType, TarScore, MaxPower);
                _ ->
                    do_combat(Role, CombatType, Type, Round + 1, ARound, BRound + 1, MaxPower, TarScore, AStatInfo, [])

            end;
        _ ->
            case AtkGroup == [] of
                true when CombatType == ?COMBAT_TYPE_ARENA_ELITE ->
                    {false, ?T("没有布阵, 无法战斗")};
                true ->
                    put(arena_elite_win_count, {WinCount, LoseCount + 1}),
                    case LoseCount >= 1 of
                        true ->
                            do_combat_over(Role, CombatType, TarScore, MaxPower);
                        _ ->
                            do_combat(Role, CombatType, Type, Round + 1, ARound + 1, BRound, MaxPower, TarScore, [], BStatInfo)
                    end;
                _ ->
                    AManifesto1 = arena_elite_manifesto:get_manifesto_id(Role, 1),
                    BManifesto1 = arena_elite_manifesto:get_manifesto_id(Manifesto, 1),
                    AManifesto2 = arena_elite_manifesto:get_manifesto_id(Role, 2),
                    BManifesto2 = arena_elite_manifesto:get_manifesto_id(Manifesto, 2),
                    AManifesto3 = arena_elite_manifesto:get_manifesto_id(Role, 3),
                    BManifesto3 = arena_elite_manifesto:get_manifesto_id(Manifesto, 3),
                    {ok, CRole0} = role_convert:do(combat_role, Role),
                    CRole = CRole0#combat_role{conn_pid = 0, group = ?COMBAT_GROUP_A, is_auto = true, is_offline = true, auto_watch_model = ?COMBAT_AUTO_WATCH_MODEL_IN_UI, watching = ?false},
                    ReplayInfo0 = replay_hall:convert(#replay_info{}, a, Role, #{formation_type => FormationType, type => SpriteFormationType, round => ARound}),
                    ReplayInfo = replay_hall:convert(ReplayInfo0, b, ArenaRole, #{formation_type=>BFormationType, sprite_lev => SpriteLev, sprites => Sprites}),
                    ArenaEliteSprite = [{2, MySpriteLev}, {3, MySprites}, {4, SpriteLev}, {5, Sprites}],
                    AtkGroup1 = combat_attr:calc(AtkGroup, CombatType, Role),
                    DefendList1 = combat_attr:calc(DefendList, CombatType, ArenaRole),
                    AtkAddPower = lists:sum([AddPower || #fight_object{guild_break_power = AddPower} <- AtkGroup1]),
                    DefendAddPower = lists:sum([AddPower || #fight_object{guild_break_power = AddPower} <- DefendList1]),
                    Args = #{
                      on_role_combat_end => {?MODULE, combat_over, [{CombatType, Type, Round, ARound, BRound, TarScore, TarPower, MaxPower, FormationType, BFormationType, TarId, ArenaEliteSprite, AtkAddPower, DefendAddPower}]}
                      ,ext_args => [{cli_ext_args, [Round, WinCount, LoseCount, AManifesto1, BManifesto1, AManifesto2, BManifesto2, AManifesto3, BManifesto3]}, {is_show_panel, false}]
                      ,formation => [{?COMBAT_GROUP_A, FormationType, 0}, {?COMBAT_GROUP_B, BFormationType, 0}]
                      ,target_role_name => TarName, combat_role => CRole, replay_info => ReplayInfo
                     },



                    SpriteObj = sprite_tree:gen_fight_object_type(Role, SpriteFormationType, ARound),
                    put('is_multiple_combat', ?true),

                    case combat_lib:start_combat(Role, CombatType,SpriteObj ++ AtkGroup1, [DefendList1], Args) of
                        {ok, _CombatPid} ->
                            ?DEBUG("do_combat==~ts====~w ~w", [Role#role.name, Round, CombatType]),
                            sys_conn:pack_send(10957,{}),
                            case Round == 1 of
                                true ->
                                    log:save(task, {Role, 0, ArenaLev, integer_to_binary(ArenaLev), 92, ?LS("跨服段位赛"), ?LS("战斗开始")});
                                _ ->
                                    skip
                            end,
                            {ok, Role};
                        {false, Err} ->
                            case Round == 1 of
                                true ->
                                    ?ERR("do_combat==~ts====~w ~w ~w", [Role#role.name, Round, CombatType, Err]),
                                    erase('is_multiple_combat'),
                                    {false, Err};
                                _ ->
                                    do_combat(Role, CombatType, Type, Round + 1, ARound + 1, BRound + 1, MaxPower, TarScore, [], [])
                            end
                    end
            end
    end.

%% @doc 合并伙伴血量
merge_partner_hp([], PList) ->
    PList;
merge_partner_hp([#{object_id := PId, hp := Hp, hp_max := HpMax} | T], PList) ->
    merge_partner_hp(T, lists:keystore(PId, 1, PList, {PId, util:ceil(Hp * 100 / HpMax)})).

%% 转换结构
to_fight_defends(Role, #arena_elite_role{id = RoleId, lev = Rolelev, name = Name, defense = Defense, break_groups = BreakGroups}, Type, Round) ->
    {_, List} = case lists:keyfind(Type, 1, Defense) of
                    {Type, []} ->
                        OType = util:if_true(Type == ?m_arena_elite_defens_normal, ?m_arena_elite_defens_king, ?m_arena_elite_defens_normal),
                        case lists:keyfind(OType, 1, Defense) of
                            {_, [F|_]} ->
                                ?ERR("玩家~ts ~w阵容为空，获取~w阵容", [Name, Type, OType]),
                                {Type, [F#arena_elite_rival_defense{order = 1}]};
                            _ ->
                                ?ERR("玩家~ts常规赛王者赛阵容均为空", [Name]),
                                {Type, []}
                        end;
                    {Type, LTemp} -> {Type, LTemp};
                    _ -> {Type, []}
                end,
    case lists:keyfind(Round, #arena_elite_rival_defense.order, List) of
        #arena_elite_rival_defense{hallows_id = HallowsId, hallows_lev = HallowsLev, hallows_skill_lev = HallowsSkillLev, formation_type = FormationType,
            partner_infos = PartnerDefense, hallows_look_id = HallowsLookId, hallows_lucky = HallowsLucky, hallows_seal = HallowsSeal, hallows_all_look_ids = AllLooksIds, extra = Extra} ->
            HallowsRefine = list_util:keyfind(?arena_elite_rival_defense_hallows_refine, Extra, 0),
            {SpriteLev, _SpriteBreak, SpriteAttr, Sprites} = list_util:keyfind(?arena_elite_rival_defense_sprite_info, Extra, {0, 0, undefined, []}),
            {FormationType, sprite_tree:gen_fight_object(Rolelev, SpriteLev, SpriteAttr, Sprites)
                ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowsRefine)
                ++ [gen_def_fight_objects_(PartnerInfo, FormationType, RoleId, Role) || PartnerInfo <- PartnerDefense], SpriteLev, Sprites};
        _ ->
            {1, [], 0, []}
    end.
gen_def_fight_objects_(#arena_partners_info{
        pos = Pos
        ,id = Id
        ,bid = Bid
        ,lev = Lev
        ,star = Star
        ,break_lev = BreakLev
        ,dower_skill = DowerSkill
        ,power = Power

        ,attr = Attr
        ,set_skill = SetSkill
        ,extra = Extra
    },
    FormationType, RoleId, Role) ->
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
    P0 = partner:init_partner(Role, BaseData, Id, Lev, Star),
    P = partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev, dower_skill = DowerSkill}),
    P1 = P#partner{all_attr = Attr, power = Power, lev = Lev, star = Star, break_lev = BreakLev, set_skills = SetSkill, use_skin = list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, Extra, 0),
        resonate_lev = list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Extra, 0)},
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.

to_round_log(#role{id = RoleId}, CombatResult, ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics, ArenaEliteSprite, AtkAddPower, DefendAddPower) ->
    to_round_log(RoleId, CombatResult, ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics, ArenaEliteSprite, AtkAddPower, DefendAddPower);
to_round_log(RoleId, #combat_result{action_count = ActionCount, replay_id = ReplayId, a_stat_info = AStatInfo, b_stat_info = BStatInfo, result = ResultT}
        , ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics, ArenaEliteSprite, AtkAddPower, DefendAddPower) ->
    {APower, APlist, AEndHp} = to_p_list(AStatInfo),
    {BPower, BPlist, BEndHp} = to_p_list(BStatInfo),
    %% @todo 这里加个录像id引起,因为录像模块在录像id30秒内没引用会删除 lfl.2019.8.31
    combat_replay_mgr:acc_replay_reference(ReplayId),
    Ext = [{1, HurtStatistics} | ArenaEliteSprite] ++ [{6, AtkAddPower}, {7, DefendAddPower}],
    #arena_replay_info{
        id = ReplayId
        ,round = ActionCount
        ,ret = ResultT
        ,time = date:unixtime()

        ,a_id = RoleId
        ,a_power = APower
        ,a_formation_type = FormationType
        ,a_order = ARound
        ,a_end_hp = AEndHp

        ,b_id = TarId
        ,b_power = BPower
        ,b_formation_type = BFormationType
        ,b_order = BRound
        ,b_end_hp = BEndHp

        ,a_plist = APlist
        ,b_plist = BPlist
        ,ext = Ext
    }.
to_p_list(StatInfo) ->
    Fun = fun(#{pos := Pos, extra_data:= ExtraData, star := Star, power := Power, lev := Lev, object_bid := ObjectBid, hp := Hp, hp_max := HpMax}, {Acc1, Acc2, Acc3, Acc4}) ->
        ReplayP =
        #arena_replay_partner{
            pos = combat_target:logic_pos(Pos)
            ,bid = ObjectBid
            ,lev = Lev
            ,star = Star
            ,ext = [{?FIGHT_OBJECT_EXTRA_SKIN, list_util:keyfind(?FIGHT_OBJECT_EXTRA_SKIN, ExtraData, 0)}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, list_util:keyfind(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ExtraData, 0)}]
        },
        {Acc1+Power, [ReplayP|Acc2], Acc3+Hp, Acc4+HpMax}
    end,
    {AllPower, PList, AllHp, AllMaxHp} = lists:foldl(Fun, {0, [], 0, 0}, StatInfo),
    {AllPower, PList, util:ceil(AllHp*100/AllMaxHp)}.
to_combat_log(Role = #role{id = Id, name = Name, face_id = FaceId, lev = Lev, m_arena_elite = #m_arena_elite{lev = EliteLev,
    rival_info = [{_, #arena_elite_role{face_update_time = DefFaceUpdateTime, face_file = DefFaceFile, id = Id2, name = Name2, face = FaceId2, elite_lev = EliteLev2, lev = Lev2}}]}},
    ReplayList, CombatType, Ret, WinCount, LoseCount) ->
    {_, AtkFaceFile, AtkFaceUpdateTime} = role_face:face_info(Role),
    #arena_elite_log{
        atk_id = Id
        ,atk_name = Name
        ,atk_face = FaceId
        ,atk_lev = Lev
        ,atk_elite_lev = EliteLev

        ,def_id = Id2
        ,def_name = Name2
        ,def_face = FaceId2
        ,def_lev = Lev2
        ,def_elite_lev = EliteLev2

        ,ret = Ret
        ,win_count = WinCount
        ,lose_count = LoseCount
        ,combat_type = CombatType

        ,replay_list = ReplayList
        ,time = date:unixtime()

        ,atk_face_update_time = AtkFaceUpdateTime %% 自定义头像更新时间
        ,atk_face_file = AtkFaceFile    %% 自定义头像
        ,def_face_update_time = DefFaceUpdateTime %% 自定义头像更新时间
        ,def_face_file = DefFaceFile     %% 自定义头像
    }.

%% @doc 战斗结束
-spec combat_over(#role{}, #combat_result{}, #combat{}, tuple()) -> {ok, #role{}}.
%% @doc 战斗结算处理
combat_over(Role = #role{ui_combat_type = UiCombatType}, CombatResult = #combat_result{replay_id = ReplayId, hurt_statistics = HurtStatistics, a_stat_info = AStatInfo, b_stat_info = BStatInfo, result = ResultT}, _Combat,
    {?COMBAT_TYPE_ARENA_ELITE_KING, Type, Round,  ARound, BRound, TarScore, _TarPower, MaxPower, FormationType, BFormationType, TarId, ArenaEliteSprite, AtkAddPower, DefendAddPower}) ->
    put(arena_elite_hurt_statistics, [{Round, ARound, BRound, HurtStatistics, ReplayId} | util:get(arena_elite_hurt_statistics, [])]),

    {MvpBid, _MvpHurt, TotalHurt} = calc_mvp(AStatInfo, 0, 0, 0),
    put(arena_elite_total_hurt, max(TotalHurt, util:get(arena_elite_total_hurt, 0))),
    put(arena_elite_mvp_bid, [MvpBid | util:get(arena_elite_mvp_bid, [])]),

    {OldWinCount, OldLose} = util:get(arena_elite_win_count, {0, 0}),
    {WinCount, Lose} =
    case ResultT == ?COMBAT_RESULT_WIN of
        true ->
            put(arena_elite_win_count, {OldWinCount + 1, OldLose}),
            {OldWinCount + 1, OldLose};
        _ ->
            put(arena_elite_win_count, {OldWinCount, OldLose + 1}),
            {OldWinCount, OldLose + 1}
    end,

    OldRoundLog = util:get(arena_elite_round_log, []),
    RoundLog = to_round_log(Role, CombatResult, ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics, ArenaEliteSprite, AtkAddPower, DefendAddPower),
    put(arena_elite_round_log, [{Round, RoundLog} | OldRoundLog]),
    ?DEBUG("==精英赛战斗结束,胜场:~w, 败场:~w", [WinCount, Lose]),
    if
        WinCount >= 2 orelse Lose >= 2 ->
            do_combat_over(Role, ?COMBAT_TYPE_ARENA_ELITE_KING, TarScore, MaxPower);
        ResultT == ?COMBAT_RESULT_WIN ->
            case UiCombatType == ?COMBAT_TYPE_ARENA_ELITE of
                true ->
                    put(arena_elite_do_combat_arge, {?COMBAT_TYPE_ARENA_ELITE_KING, Type, Round + 1, ARound, BRound + 1, MaxPower, TarScore, AStatInfo, []}),
                    put(arena_elite_do_combat_timer, erlang:send_after(1000*2, self(), {apply_async, {?MODULE, do_combat2, []}})),
                    ok;
                _ ->
                    do_combat(Role, ?COMBAT_TYPE_ARENA_ELITE_KING, Type, Round + 1, ARound, BRound + 1, MaxPower, TarScore, AStatInfo, [])
            end;

%%            do_combat(Role, ?COMBAT_TYPE_ARENA_ELITE_KING, Type, Round + 1, ARound, BRound + 1, MaxPower, TarScore, AStatInfo, []);
        true ->
            case UiCombatType == ?COMBAT_TYPE_ARENA_ELITE of
                true ->
                    put(arena_elite_do_combat_arge, {?COMBAT_TYPE_ARENA_ELITE_KING, Type, Round + 1, ARound + 1, BRound, MaxPower, TarScore, [], BStatInfo}),
                    put(arena_elite_do_combat_timer, erlang:send_after(1000*2, self(), {apply_async, {?MODULE, do_combat2, []}})),
                    ok;
                _ ->
                    do_combat(Role, ?COMBAT_TYPE_ARENA_ELITE_KING, Type, Round + 1, ARound + 1, BRound, MaxPower, TarScore, [], BStatInfo)
            end
%%            do_combat(Role, ?COMBAT_TYPE_ARENA_ELITE_KING, Type, Round + 1, ARound + 1, BRound, MaxPower, TarScore, [], BStatInfo)
    end;
combat_over(Role = #role{id = RoleId, arena_elite_power = Power, name = RoleName, m_arena_elite = MArenaElite = #m_arena_elite{rival_info = [{_, TarRole = #arena_elite_role{power = TarPower, name = TarName}}|_],frist_ref_time = FristRefTime,lev_reward = LevReward, had_combat_num = AllCombatNum, score = Score, lev = Lev, promoted_info = PromotedInfo}},
    CombatResult = #combat_result{replay_id = ReplayId, hurt_statistics = HurtStatistics, a_stat_info = AStat, result = ResultT}, _Combat,
    {CombatType, _Type, _Round,  ARound, BRound, TarScore, _TarPower, MaxPower, FormationType, BFormationType, TarId = {_, TarSrvId}, ArenaEliteSprite, AtkAddPower, DefendAddPower}) ->
    IsPromoted = util:if_true(PromotedInfo == [], false, true),
    Result = util:if_true(ResultT == ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE),
    {NewScoreT, NewLev, NewPromotedInfo, PushPromotedInfo} = do_calc_score(Role, Result, IsPromoted, CombatType, TarScore, MaxPower),
    ?DEBUG("elite_combat_over=~ts===~w", [Role#role.name, Result]),

    NewLevReward = case lists:keyfind(NewLev, 1, LevReward) of
        {_, 0} -> lists:keyreplace(NewLev, 1, LevReward, {NewLev, 1});
        _ -> LevReward
    end,

    {WinCount, LossCount} = util:if_true(ResultT == ?COMBAT_RESULT_WIN, {1, 0}, {0,1}),

    RoundLog = to_round_log(Role, CombatResult, ARound, BRound, TarId, FormationType, BFormationType, HurtStatistics, ArenaEliteSprite, AtkAddPower, DefendAddPower),
    ReplayList = [{1, RoundLog}],
    CombatLog = to_combat_log(Role, ReplayList, CombatType, ResultT, WinCount, LossCount),
    arena_elite_log_mgr:save_log({RoleId, Power, TarPower, CombatLog}),
    cluster_lib:cast(TarSrvId, arena_elite_log_mgr, save_log, [{TarId, CombatLog}]),
%%    arena_elite_log_mgr:info({add_log, CombatLog}),

    %% 连胜处理
    NewFristRefTime = util:if_true(Result == ?COMBAT_RESULT_WIN, FristRefTime + 1, 0),
    %% 连胜传闻
    NoticeList = arena_elite_data:get_constant(wins_time_condition),
    case lists:member(NewFristRefTime, NoticeList) of
        true ->
            NoticeMsg = color:msg(?T("~ts玩家愈战愈勇，已在~ts中豪取~ts，谁来阻止他？我要参与~ts"),
                [{name, RoleId, RoleName}, {string, {blue, ?T("精英段位赛")}}, {string, {green, util:fbin(?T("~w连胜"), [NewFristRefTime])}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg);
        _ -> ok
    end,

    %% 段位升级传闻
    case NewLev > Lev andalso NewLev >= arena_elite_data:get_constant(hearsay_lev_condition) of
        true ->
            Name = arena_elite_data:get_lev_name(NewLev),
            NoticeMsg2 = color:msg(?T("在豪强云集的精英段位赛中，玩家~ts击败了一位又一位强者，在英勇的战姿下成功升至~ts段位！~ts"),
                [{name, RoleId, RoleName}, {string, {blue, util:fbin(?T("【~ts】"), [Name])}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg2);
        _ -> ok
    end,

    NewScore = util:if_true(NewLev == 1, max(0, NewScoreT), NewScoreT),
    NewMArenaElite = MArenaElite#m_arena_elite{frist_ref_time = NewFristRefTime, score = NewScore, had_combat_num = AllCombatNum + 1, lev = NewLev, promoted_info = NewPromotedInfo, lev_reward = NewLevReward, rival_info = []},
    NewRole = Role#role{m_arena_elite = NewMArenaElite},

    {NewRole2, Awards} = get_combat_award(NewRole, Lev, Result, MaxPower, CombatType, {Score, NewScore, Lev, NewLev, TarScore}),
    OldContCount = var:get_var(NewRole2, acc, ?var_arena_elite_win_count, 0),
    NewContCount = util:if_true(ResultT == ?COMBAT_RESULT_WIN, OldContCount + 1, 0),
    NewRole2_2 = var:set_var(NewRole2, acc, ?var_arena_elite_win_count, NewContCount),
    catch role_weekly_mgr:info({arena_elite_lev, RoleId, NewLev}),
    Evts = [#evt_arena_elite_combat_count{}, #evt_arena_elite_rank{rank = NewLev}, #evt_arena_elite_cont_win{count = NewContCount}, #evt_arena_elite_champion{combat_type = CombatType}],
    NewRole3 = case Result of
                   ?COMBAT_RESULT_WIN ->
                       role_trigger:fire([#evt_arena_elite_win_count{} | Evts] ,NewRole2_2);
                   _ ->
                       role_trigger:fire(Evts, NewRole2_2)
               end,

    get_rival_info(NewRole),

    erase(arena_elite_hurt_statistics),
    erase(arena_elite_win_count),
    erase(arena_elite_round_log),
    erase(arena_elite_total_hurt),
    erase(arena_elite_mvp_bid),

    PusScore = arena_elite_data:get_all_score(Lev) + Score,
    NPusScore = arena_elite_data:get_all_score(NewLev) + NewScore,
    PushAddScore = util:if_true(NewLev>Lev, NewScore, NPusScore - PusScore),

    {MvpBid, _MvpHurt, TotalHurt} = calc_mvp(AStat, 0, 0, 0),
    NewRole4 = add_role_log(NewRole3, TarRole, CombatType, ResultT, [MvpBid], TotalHurt),
    NewRole5 = case Result of
                   ?COMBAT_RESULT_WIN ->
                       arena_elite_war_order:add_win_count(NewRole4);
                   _ ->
                       NewRole4
               end,
    do_update_c_arena_role(NewRole5),
    arena_elite_mirror:update_mirror(NewRole5),
    case Result of
        ?COMBAT_RESULT_WIN ->
            log:save(task, {Role, 1, Lev, integer_to_binary(Lev), 92, ?LS("跨服段位赛"), ?LS("战斗胜利")});
        _ ->
            log:save(task, {Role, 2, Lev, integer_to_binary(Lev), 92, ?LS("跨服段位赛"), ?LS("战斗失败")})
    end,
    sys_conn:pack_send(24906, {Result, WinCount, LossCount, CombatType, PushPromotedInfo, Lev, NewLev, PusScore, Score, NewScore, PushAddScore, Awards, [{1, 1, 1, HurtStatistics, ReplayId}], TarName}),
    {ok, NewRole5}.
do_combat_over(Role = #role{id = RoleId, power = Power, name = RoleName, m_arena_elite = MArenaElite = #m_arena_elite{rival_info = [{_, TarRole = #arena_elite_role{power = TarPower, name = TarName}}|_], frist_ref_time = FristRefTime, lev_reward = LevReward, had_combat_num = AllCombatNum, score = Score, lev = Lev, promoted_info = PromotedInfo}}, CombatType, TarScore, MaxPower) ->
    IsPromoted = util:if_true(PromotedInfo == [], false, true),
    ?DEBUG("elite_combat_over=~ts===~w", [Role#role.name, TarScore]),
    erase('is_multiple_combat'),

    {WinCount, LoseCount} = util:get(arena_elite_win_count, {0, 0}),
    Result = util:if_true(WinCount >= LoseCount, ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE),
    {NewScoreT, NewLev, NewPromotedInfo, PushPromotedInfo} = do_calc_score(Role, Result, IsPromoted, CombatType, TarScore, MaxPower),

    NewLevReward = case lists:keyfind(NewLev, 1, LevReward) of
                       {_, 0} -> lists:keyreplace(NewLev, 1, LevReward, {NewLev, 1});
                       _ -> LevReward
                   end,
    NewScore = util:if_true(NewLev == 1, max(0, NewScoreT), NewScoreT),

    %% 连胜处理
    NewFristRefTime = util:if_true(Result == ?COMBAT_RESULT_WIN, FristRefTime + 1, 0),
    %% 连胜传闻
    NoticeList = arena_elite_data:get_constant(wins_time_condition),
    case lists:member(NewFristRefTime, NoticeList) of
        true ->
            NoticeMsg = color:msg(?T("~ts玩家愈战愈勇，已在~ts中豪取~ts，谁来阻止他？我要参与~ts"),
                [{name, RoleId, RoleName}, {string, {blue, ?T("精英段位赛")}}, {string, {green, util:fbin(?T("~w连胜"), [NewFristRefTime])}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg);
        _ -> ok
    end,

    NewMArenaElite = MArenaElite#m_arena_elite{score = NewScore, frist_ref_time = NewFristRefTime, lev = NewLev, had_combat_num = AllCombatNum + 1, promoted_info = NewPromotedInfo, lev_reward = NewLevReward, rival_info = []},
    NewRole = Role#role{m_arena_elite = NewMArenaElite},

    {NewRole2, Awards} = get_combat_award(NewRole, Lev, Result, MaxPower, CombatType, {Score, NewScore, Lev, NewLev, TarScore}),
    OldContCount = var:get_var(NewRole2, acc, ?var_arena_elite_win_count, 0),
    NewContCount = util:if_true(Result == ?COMBAT_RESULT_WIN, OldContCount + 1, 0),
    NewRole2_2 = var:set_var(NewRole2, acc, ?var_arena_elite_win_count, NewContCount),
    Evts = [#evt_arena_elite_combat_count{}, #evt_arena_elite_rank{rank = NewLev}, #evt_arena_elite_cont_win{count = NewContCount}, #evt_arena_elite_champion{combat_type = CombatType}],
    NewRole3 = case Result of
                   ?COMBAT_RESULT_WIN ->
                       role_trigger:fire([#evt_arena_elite_win_count{} | Evts] ,NewRole2_2);
                   _ ->
                       role_trigger:fire(Evts ,NewRole2_2)
               end,

    get_rival_info(NewRole),

    HurtStatistics = util:get(arena_elite_hurt_statistics, []),

    ReplayList = util:get(arena_elite_round_log, []),
    CombatLog = #arena_elite_log{def_id = TarId = {_, TarSrvId}} = to_combat_log(Role, ReplayList, CombatType, Result, WinCount, LoseCount),
    arena_elite_log_mgr:save_log({RoleId, Power, TarPower, CombatLog}),
    cluster_lib:cast(TarSrvId, arena_elite_log_mgr, save_log, [{TarId, CombatLog}]),

    %% 段位升级传闻
    case NewLev > Lev andalso NewLev >= arena_elite_data:get_constant(hearsay_lev_condition) of
        true ->
            Name = arena_elite_data:get_lev_name(NewLev),
            NoticeMsg2 = color:msg(?T("在豪强云集的精英段位赛中，玩家~ts击败了一位又一位强者，在英勇的战姿下成功晋级至~ts段位！~ts"),
                [{name, RoleId, RoleName}, {string, {blue, util:fbin(?T("【~ts】"), [Name])}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg2);
        _ -> ok
    end,

    PusScore = arena_elite_data:get_all_score(Lev) + Score,
    NPusScore = arena_elite_data:get_all_score(NewLev) + NewScore,
%%    PushAddScore = NPusScore - PusScore,
    PushAddScore = util:if_true(NewLev>Lev, NewScore, NPusScore - PusScore),

    TotalHurt = util:get(arena_elite_total_hurt, 0),
    MvpBids = util:get(arena_elite_mvp_bid, []),

    erase(arena_elite_hurt_statistics),
    erase(arena_elite_win_count),
    erase(arena_elite_round_log),
    erase(arena_elite_total_hurt),
    erase(arena_elite_mvp_bid),

    ?DEBUG("==精英赛战斗结束,胜场:~w, 败场:~w", [WinCount, LoseCount]),

    NewRole4 = add_role_log(NewRole3, TarRole, CombatType, Result, MvpBids, TotalHurt),
    NewRole5 = case Result of
                   ?COMBAT_RESULT_WIN ->
                       arena_elite_war_order:add_win_count(NewRole4);
                   _ ->
                       NewRole4
               end,
    do_update_c_arena_role(NewRole5),
    arena_elite_mirror:update_mirror(NewRole5),
    case Result of
        ?COMBAT_RESULT_WIN ->
            log:save(task, {Role, 1, Lev, integer_to_binary(Lev), 92, ?LS("跨服段位赛"), ?LS("战斗胜利")});
        _ ->
            log:save(task, {Role, 2, Lev, integer_to_binary(Lev), 92, ?LS("跨服段位赛"), ?LS("战斗失败")})
    end,

    sys_conn:pack_send(24906, {Result, WinCount, LoseCount, CombatType, PushPromotedInfo, Lev, NewLev, PusScore, Score, NewScore, PushAddScore, Awards, HurtStatistics, TarName}),
    {ok, NewRole5}.

%% 个人战斗记录数据统计
add_role_log(Role = #role{id = RoleId, m_arena_elite = MA = #m_arena_elite{lev = Lev, score = Score, log = Log}}, TarRole, CombatType, ResultT, MvpBid, TotalHurt) ->
    Period =
        case sys_env:get(arena_elite_state) of
            {_, _, _, PeriodT} -> PeriodT;
            _ -> 0
        end,
    LogScore = arena_elite_data:get_all_score(Lev) + Score,
    %% 总记录
    ZoneId = arena_elite_mgr:get_zid(RoleId),
    Rank = arena_elite_mgr:get_role_ranks(RoleId, ZoneId),

    Log1 = list_util:keyfind(0, #m_arena_elite_log.period, Log, #m_arena_elite_log{log_zone_id = ZoneId, log_rank = Rank}),
    %% 当前周期记录
    Log2 = list_util:keyfind(Period, #m_arena_elite_log.period, Log, #m_arena_elite_log{period = Period, log_zone_id = ZoneId, log_rank = Rank}),
    NewLog1 = to_new_log(Log1, TarRole, CombatType, ResultT, MvpBid, TotalHurt, Lev, LogScore, ZoneId, Rank),
    NewLog2 = to_new_log(Log2, TarRole, CombatType, ResultT, MvpBid, TotalHurt, Lev, LogScore, ZoneId, Rank),
    NewLog3 = lists:keystore(0, #m_arena_elite_log.period, Log, NewLog1),
    NewLog4 = lists:keystore(Period, #m_arena_elite_log.period, NewLog3, NewLog2),
    Role#role{m_arena_elite = MA#m_arena_elite{log = NewLog4}}.
to_new_log(Log = #m_arena_elite_log{
    max_lev = OldLev
    ,max_score = OldScore
    ,combat_win_count1 = OldCount1               %% 常规赛总胜场
    ,combat_all_count1 = OldAllCount1               %% 常规赛总场数
    ,combat_win_count2 = OldCount2               %% 王者赛总胜场
    ,combat_all_count2 = OldAllCount2               %% 王者赛总场数
    ,max_dps = OldDps                         %% 历史单场最高伤害
    ,mvp_info = OldMvpList                       %% mvp次数统计{bid,次数}
    ,winning_streak = WinStreak                  %% 最大连胜数
    ,winning_streak_now = WinStreakNow              %% 当前连胜数
    ,extra = ExtraData                          %% 额外数据
    ,beast_rivl_info = BeastRivlInfo}, TarRole = #arena_elite_role{elite_lev = LevT2, score = ScoreT2}, CombatType, ResultT, MvpBids, TotalHurt, Lev, LogScore, ZoneId, Rank) ->
    RoleScore = arena_elite_data:get_all_score(LevT2) + ScoreT2,

    {NewCount1, NewAllCount1} = get_log_combat_count(OldCount1, OldAllCount1, ?COMBAT_TYPE_ARENA_ELITE, CombatType, ResultT),
    {NewCount2, NewAllCount2} = get_log_combat_count(OldCount2, OldAllCount2, ?COMBAT_TYPE_ARENA_ELITE_KING, CombatType, ResultT),

    Type = util:if_true(CombatType == ?COMBAT_TYPE_ARENA_ELITE, ?arena_elite_extra_data_five_result_nomal, ?arena_elite_extra_data_five_result_king),
    FiveResult = list_util:keyfind(Type, ExtraData, []),
    {FiveResults, _} = list_util:split(100, [ResultT | FiveResult]),

    NewExtraData = lists:keystore(Type, 1, ExtraData, {Type, FiveResults}),

    Fun = fun(BidT, Acc) ->
        list_util:keyadd(BidT, 1, Acc)
    end,
    MvpList = lists:foldl(Fun, OldMvpList, MvpBids),
    NewWinStreakNow = util:if_true(ResultT == ?COMBAT_RESULT_WIN, WinStreakNow + 1, 0),
    NewBeastRivlInfo = case BeastRivlInfo of
                           #arena_elite_role_best{score = ScoreT1} when ScoreT1 > RoleScore ->
                               BeastRivlInfo;
                           _ ->
                               to_arena_elite_role_best(TarRole, RoleScore, CombatType)
                       end,

    Log#m_arena_elite_log{
        max_lev = max(OldLev, Lev)
        ,max_score = max(LogScore, OldScore)
        ,combat_win_count1 = NewCount1               %% 常规赛总胜场
        ,combat_all_count1 = NewAllCount1            %% 常规赛总场数
        ,combat_win_count2 = NewCount2               %% 王者赛总胜场
        ,combat_all_count2 = NewAllCount2            %% 王者赛总场数
        ,max_dps = max(OldDps, TotalHurt)            %% 历史单场最高伤害
        ,mvp_info = MvpList                          %% mvp次数统计{bid,次数}
        ,winning_streak = max(WinStreak, NewWinStreakNow)                  %% 最大连胜数
        ,winning_streak_now = NewWinStreakNow           %% 当前连胜数
        ,beast_rivl_info = NewBeastRivlInfo
        ,extra = NewExtraData
        ,log_zone_id = ZoneId
        ,log_rank = Rank
    }.

get_log_combat_count(Count, AllCount, CombatType, CombatType, ?COMBAT_RESULT_WIN) -> {Count + 1, AllCount + 1};
get_log_combat_count(Count, AllCount, CombatType, CombatType, ?COMBAT_RESULT_LOSE) -> {Count, AllCount + 1};
get_log_combat_count(Count, AllCount, _, _, _) -> {Count, AllCount}.

calc_mvp([], TotalHurt, MvpHurt, MvpBid) ->
    {MvpBid, MvpHurt, TotalHurt};
calc_mvp([#{object_bid := Bid, hurt := Hurt} | T], TotalHurt, MvpHurt, MvpBid) ->
    case Hurt > MvpHurt of
        true ->
            calc_mvp(T, TotalHurt + Hurt, Hurt, Bid);
        _ ->
            calc_mvp(T, TotalHurt + Hurt, MvpHurt, MvpBid)
    end.

to_arena_elite_role_best(TarRole = #arena_elite_role{face_update_time = FaceUpdateTime, face_file = FaceFile, id = TarId, defense = Defense}, RoleScore, CombatType) ->
    Type = util:if_true(CombatType == ?COMBAT_TYPE_ARENA_ELITE_KING, ?m_arena_elite_defens_king, ?m_arena_elite_defens_normal),
    {_, List} = lists:keyfind(Type, 1, Defense),
    Powers = [{Order, lists:sum([PPower || #arena_partners_info{power = PPower} <- PartnerDefense])}|| #arena_elite_rival_defense{order = Order, partner_infos = PartnerDefense} <- List],
    #arena_elite_role_best{
        id = TarId                                                 %%  角色ID
        ,name = TarRole#arena_elite_role.name                         %%  角色名
        ,lev = TarRole#arena_elite_role.lev                           %%  等级
        ,sex = TarRole#arena_elite_role.sex                           %%  性别
        ,gid = TarRole#arena_elite_role.gid                           %%  联盟ID
        ,gname = TarRole#arena_elite_role.gname                       %%  联盟名称
        ,face = TarRole#arena_elite_role.face                         %%  头像
        ,power = Powers                                                 %%  战力[{队伍1，战力}，{队伍2，战力}]
        ,look_id = TarRole#arena_elite_role.look_id                   %%  形象ID
        ,score = RoleScore                                              %%  积分
        ,elite_lev = TarRole#arena_elite_role.elite_lev               %%  段位
        ,time = date:now()                                              %%  挑战时间
        ,avatar_id = TarRole#arena_elite_role.avatar_id               %%  头像框
        ,is_king = TarRole#arena_elite_role.is_king                   %%  是否获取王者赛资格
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
    }.


get_combat_award(Role, Lev, Result, MaxPower, CombatType, LogArg) ->
    DropIds = get_drop_ids({Lev, Result, CombatType}),
    Items1 =
        case drop_lib:common_drop(Role, DropIds) of
            [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
            _ -> []
        end,
    BaseAward = get_base_award({Lev, Result, CombatType}),
    OtherAwards = get_other_award(Result, MaxPower, CombatType),
    Awards = item_lib:merge(BaseAward ++ Items1, OtherAwards),
    Gain = format:val_to_gain(Awards, arena_elite),
    case role_gain:do(Role, Gain) of
        {ok, NewRoleT} ->
            log:log_gain(Gain, Role, NewRoleT, ?LS("精英赛挑战"), util:fbin(?T("精英赛挑战~w, 战力:~w, 积分参数:~w"), [CombatType, MaxPower, LogArg])),
            {NewRoleT, Awards};
        _ ->
            {Role, Awards}
    end.
do_calc_score(#role{arena_elite_power = ArenaMaxPower, m_arena_elite = #m_arena_elite{score = Score, lev = Lev, promoted_info = PromotedInfo}}, Result, IsPromoted, CombatType, TarScore, MaxPower) ->
    PusScore = arena_elite_data:get_all_score(Lev) + Score,
    TargerScore = arena_elite_data:get_targer_score(ArenaMaxPower),
    ?DEBUG("积分计算~w", [{TarScore, PusScore, TargerScore}]),
    AllScore = case Result of
                   _ when IsPromoted -> 0;
                   ?COMBAT_RESULT_WIN ->
                       {AddScore, Rio, AddScoreRio} =
                           case CombatType of
                               ?COMBAT_TYPE_ARENA_ELITE_KING -> arena_elite_data:get_constant(king_win_base_exp_add);
                               _ -> arena_elite_data:get_constant(normal_win_base_exp_add)
                           end,
                       AllAddScore = util:ceil(AddScore * (1 + max(-0.2, min((TarScore - PusScore)/PusScore, Rio))) + (max(TargerScore - PusScore, 0) * AddScoreRio)),
                       Score + AllAddScore;
                   _ ->
                       {AddScore, Rio, AddScoreRio} = case CombatType of
                                                          ?COMBAT_TYPE_ARENA_ELITE_KING -> arena_elite_data:get_constant(king_lose_base_exp_down);
                                                          _ -> arena_elite_data:get_constant(normal_lose_base_exp_down)
                                                      end,
%%                       LoseScore = util:ceil(AddScore * (1 + max(-0.2, min((PusScore - TarScore)/PusScore, Rio))) + (max(TargerScore - PusScore, 0) * AddScoreRio)),
                       LoseScore = util:ceil(AddScore * (1 + max(-0.2, min((PusScore - TarScore)/PusScore, Rio)))),

                       ScoreTemp = Score - LoseScore,
                       util:if_true(Lev == 1, max(0, ScoreTemp), ScoreTemp)
               end,
    NeedPromoted = arena_elite_data:get_need_promoted(Lev),
    {OtherExp, _} = arena_elite_data:get_init_exp(Lev),
    NeedScore = arena_elite_data:get_need_exp(Lev),
    MaxLev = lists:max(arena_elite_data:get_all_award_ids()),
    ?DEBUG("积分变化~w", [{AllScore, PusScore, TarScore}]),
    case [{Round, Satu} || {Round, Satu} <- PromotedInfo, Satu > 0] of
        _ when Lev >= MaxLev ->
            {AllScore, Lev, PromotedInfo, []};
        _ when not IsPromoted ->
            %% 计算段位升级
            if
                AllScore >= NeedScore andalso NeedPromoted == ?true ->
                    {PromotedCount, _} = arena_elite_data:get_promoted_info(Lev),
                    {AllScore, Lev, [{RoundT, 0} || RoundT<- lists:seq(1, PromotedCount)], []};
                AllScore >= NeedScore ->
                    NextLev = arena_elite_data:get_next_lev(Lev),
                    {_, AddExp1} = arena_elite_data:get_init_exp(NextLev),
                    {AllScore - NeedScore + AddExp1, NextLev, [], []};
                (AllScore + OtherExp) < 0 andalso Lev > 1 ->
                    NextLev = max(1, Lev - 1),
                    ExpTemp = arena_elite_data:get_need_exp(NextLev),

                    {ExpTemp + AllScore, NextLev, [], []};
                true ->
                    {AllScore, Lev, PromotedInfo, []}
            end;
        Temp ->
            AllCount = length(Temp),
            WinCount = length([{Round, 1} || {Round, 1} <- PromotedInfo]),
            WinCount2 = util:if_true(Result == ?COMBAT_RESULT_WIN, WinCount + 1, WinCount),
            LoseCount = length([{Round, 2} || {Round, 2} <- PromotedInfo]),
            LoseCount2 = util:if_true(Result == ?COMBAT_RESULT_LOSE, LoseCount + 1, LoseCount),

            PushPromotedInfo = lists:keyreplace(AllCount+1, 1, PromotedInfo, {AllCount+1, Result}),
            {PromotedCount, PromotedWinCount} = arena_elite_data:get_promoted_info(Lev),
            if
                WinCount2 >= PromotedWinCount  ->
                    NextLev = arena_elite_data:get_next_lev(Lev),
                    {_, AddExp1} = arena_elite_data:get_init_exp(NextLev),
                    {Score - NeedScore + AddExp1, NextLev, [], PushPromotedInfo};
                LoseCount2 > (PromotedCount - PromotedWinCount) ->
                    DelExp = arena_elite_data:get_del_exp(Lev),
                    {max(0, NeedScore - DelExp), Lev, [], PushPromotedInfo};
                true ->
                    NPromotedInfo = lists:keyreplace(AllCount+1, 1, PromotedInfo, {AllCount+1, Result}),
                    {Score, Lev, NPromotedInfo, PushPromotedInfo}
            end
    end.

get_base_award({Lev, ?COMBAT_RESULT_WIN, ?COMBAT_TYPE_ARENA_ELITE_KING}) -> arena_elite_data:get_combat_award1(Lev);
get_base_award({Lev, _Result, ?COMBAT_TYPE_ARENA_ELITE_KING}) -> arena_elite_data:get_combat_award2(Lev);
get_base_award({Lev, ?COMBAT_RESULT_WIN, ?COMBAT_TYPE_ARENA_ELITE}) -> arena_elite_data:get_combat_award3(Lev);
get_base_award({Lev, _, _}) -> arena_elite_data:get_combat_award4(Lev).

get_drop_ids({Lev, ?COMBAT_RESULT_WIN, ?COMBAT_TYPE_ARENA_ELITE_KING}) -> arena_elite_data:get_combat_drop_id3(Lev);
get_drop_ids({Lev, _Result, ?COMBAT_TYPE_ARENA_ELITE_KING}) -> arena_elite_data:get_combat_drop_id4(Lev);
get_drop_ids({Lev, ?COMBAT_RESULT_WIN, ?COMBAT_TYPE_ARENA_ELITE}) -> arena_elite_data:get_combat_drop_id1(Lev);
get_drop_ids({Lev, _, _}) -> arena_elite_data:get_combat_drop_id2(Lev).

get_item_rio(?COMBAT_RESULT_WIN, ?COMBAT_TYPE_ARENA_ELITE_KING) -> arena_elite_data:get_constant(king_win_coin_correct);
get_item_rio(_, ?COMBAT_TYPE_ARENA_ELITE_KING) -> arena_elite_data:get_constant(king_lose_coin_correct);
get_item_rio(?COMBAT_RESULT_WIN, ?COMBAT_TYPE_ARENA_ELITE) -> arena_elite_data:get_constant(normal_win_coin_correct);
get_item_rio(_, _) -> arena_elite_data:get_constant(normal_lose_coin_correct).

get_other_award(Result, MaxPower, CombatType) ->
    ItemRiods = get_item_rio(Result, CombatType),
    [{ItemId, util:ceil(Rio * MaxPower)} || {ItemId, Rio} <- ItemRiods].

%% 同步角色数据
do_update_c_arena_role(Role) ->
    PushRole = to_c_arena_role(Role),
    arena_elite_mgr:info({update_arena_role, PushRole}).

%% 角色数据转换为大世界中央服数据
to_c_arena_role(R = #role{id = RoleId, m_look = #m_look{use_id = LookId}, max_power = MaxPower, arena_elite_max_star = Star, arena_elite_power = ArenaElitePowerT, m_avatar = #m_avatar{used = AvatarId}, m_arena_elite = #m_arena_elite{period = Period, log = Log, lev = EliteLev, score = Score}}) ->
    IsKing = get_is_king(R),
    PusScore = arena_elite_data:get_all_score(EliteLev) + Score,
    ArenaElitePower = max(ArenaElitePowerT, MaxPower),
    MatchPower = get_match_power(Period, Log, IsKing, PusScore,ArenaElitePower, Star),
    WinRio = get_win_rio(Period, Log, IsKing),
    Zid = arena_elite_mgr:get_zid(RoleId),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(R),
    #c_e_role{
        id = RoleId
        ,name = R#role.name
        ,lev = R#role.lev
        ,face = R#role.face_id
        ,power = R#role.arena_elite_power
        ,look_id = LookId
        ,score = PusScore
        ,elite_lev = EliteLev
        ,avatar_id = AvatarId
        ,is_king = IsKing
        ,match_power = MatchPower
        ,win_rio = WinRio
        ,all_star = min(Star, ?m_arena_elite_max_star)
        ,zid = Zid
        ,face_update_time = FaceUpdateTime
        ,face_file = FaceFile
    }.

%% @doc 精英赛是否开启
-spec check_open(#role{}) -> {false, binary()} | {ok, atom, pos_integer(), pos_integer(), pos_integer()}.
check_open(#role{lev = Lev}) ->
    LimitLev = arena_elite_data:get_constant(open_person_lev_limit),
    case Lev >= LimitLev of
        true ->
            case arena_elite_mgr:check_open() of
                {ok, StateName, Ts, TimeOut, Period} ->
                    {ok, StateName, Ts, TimeOut, Period};
                {false, Msg} ->
                    {false, Msg}
            end;
        _ ->
            {false, util:fbin(?T("~w级开启超凡段位赛"), [LimitLev])}
    end.

%% @doc 精英赛是否开战
-spec check_combat(#role{}) -> {false, binary()} | ok.
check_combat(Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {false, Msg};
        {ok, idle, _Ts, _TimeOut, _Period} ->
            {false, ?T("超凡段位赛未开启")};
        {ok, _, _Ts, _TimeOut, Period} ->
            case  get_arena_elite_state() of
                {_, _, open} ->
                    {ok, Period};
                _ ->
                    {false, ?T("未到超凡段位赛开战时间")}
            end;
        _ ->
            {false, ?T("超凡段位赛未开启2")}
    end.

%% @doc 获取排行数据
-spec get_rank_info(#role{}) -> ok.
get_rank_info(#role{id = Id}) ->
    StartTime = sys_env:get(arena_elite_state_start_time, 0),
    EndTime = StartTime + ?day_s(arena_elite_data:get_constant(first_routine) + arena_elite_data:get_constant(second_routine) + arena_elite_data:get_constant(second_king)),

    {AwardLev, _} =
    case ets:lookup(arena_elite_reward_lev, Id) of
        [{_, AwardLevT, AwardScoreT}] ->
            {AwardLevT, AwardScoreT};
        _ ->
            {1, 1000}
    end,
    {MyRank, EndTime2} =
    case ets:lookup(arena_elite_other, hallows_award) of
        [{_, Ranks, EndTimeT}] ->
            MyRankT = case lists:keyfind(Id, 1, Ranks) of
                {_, Rank, Elev, _} ->
                    LimitLev =arena_elite_data:get_rank_limit_lev(Rank),
                    util:if_true(Elev >= LimitLev, Rank, 0);
                _ ->
                    case catch ets:lookup(arena_elite_hallows_award, Id) of
                        [{_, Rank, ELev, _} | _] ->
                            LimitLev =arena_elite_data:get_rank_limit_lev(Rank),
                            util:if_true(ELev >= LimitLev, Rank, 0);
                        _ ->
                            0
                    end
            end,
            {MyRankT, EndTimeT};
        _ ->
            {0, 0}
    end,
    case sys_env:get(arena_elite_state) of
        {first_routine, _, _,_} ->
            {MyRank, AwardLev, EndTime2, EndTime};
        _ ->
            {0, AwardLev, EndTime2, EndTime}
    end.

%% @doc 获取日志详情
get_log_info(#role{id = Id}, Type, LogId) ->
    L =
    case Type of
        1 -> arena_elite_log_mgr:get_log(Id);
        2 -> util:get(arena_elite_c_log, []);
        _ -> util:get(arena_elite_c_hall_log, [])
    end,
    PushL =
    case lists:keyfind(LogId, #arena_elite_log.id, L) of
        #arena_elite_log{replay_list = Replays} ->
            [{Round, ReplayLog, [arena_elite_ver:do_partner_hurt_ver(T) || T <- list_util:keyfind(1, Ext, [])],
                list_util:keyfind(2, Ext, 0), list_util:keyfind(3, Ext, []), list_util:keyfind(4, Ext, 0), list_util:keyfind(5, Ext, []),
                list_util:keyfind(6, Ext, 0), list_util:keyfind(7, Ext, 0)}
                || {Round, ReplayLog = #arena_replay_info{ext = Ext}} <- Replays];
        _ -> []
    end,
    sys_conn:pack_send(24931, {Type, LogId, PushL}).

%% @doc 获取日志数据
-spec get_log(#role{}, pos_integer()) -> ok.
get_log(#role{id = Id}, 1) ->         %% 个人记录
    L = arena_elite_log_mgr:get_log(Id),
    sys_conn:pack_send(24930, {1, L});
get_log(#role{pid = RolePid, id = {_, Sid}, lev = Lev}, 3) ->   %% 录像馆
    case role_misc:check_cd(arena_elite_get_c_hall_log, 60000) of
        false ->
            case get(arena_elite_c_hall_log) of
                L = [_|_] ->
                    sys_conn:pack_send(24930, {3, L});
                _ ->
                    case big_world_lib:cast(center, c_arena_elite_mgr, info, [{get_hall_log, RolePid, Lev, Sid}]) of
                        {error, _} -> sys_conn:pack_send(24930, {3, []});
                        _ -> ok
                    end
            end;
        _ ->
            case big_world_lib:cast(center, c_arena_elite_mgr, info, [{get_hall_log, RolePid, Lev, Sid}]) of
                {error, _} -> sys_conn:pack_send(24930, {3, []});
                _ -> ok
            end
    end;
get_log(#role{pid = RolePid, id = {_, Sid}}, _) -> %% 大神风采
    case role_misc:check_cd(arena_elite_get_c_log, 60000) of
        false ->
            case get(arena_elite_c_log) of
                L = [_|_] ->
                    sys_conn:pack_send(24930, {2, L});
                _ ->
                    case big_world_lib:cast(center, c_arena_elite_mgr, info, [{get_log, RolePid, Sid}]) of
                        {error, _} -> sys_conn:pack_send(24930, {2, []});
                        _ -> ok
                    end
            end;
        _ ->
            case big_world_lib:cast(center, c_arena_elite_mgr, info, [{get_log, RolePid, Sid}]) of
                {error, _} -> sys_conn:pack_send(24930, {2, []});
                _ -> ok
            end
    end.

%% @doc 获取排行数据
-spec push_c_log(#role{}, list(), pos_integer()) -> {ok, #role{}}.
push_c_log(Role, L, 2) ->
    put(arena_elite_c_log, L),
    sys_conn:pack_send(24930, {2, L}),
    {ok, Role};
push_c_log(Role, L, _) ->
    put(arena_elite_c_hall_log, L),
    sys_conn:pack_send(24930, {3, L}),
    {ok, Role}.

%%%% @doc 获取排行数据
%%-spec push_rank_info(#role{}) -> ok.
%%push_rank_info(#role{id = Id}) ->
%%    L = ets:tab2list(arena_elite_rank),
%%    MyRank = case lists:keyfind(Id, #arena_elite_rank.id, L) of
%%                 #arena_elite_rank{rank = Rank} ->
%%                     Rank;
%%                 _ -> 0
%%             end,
%%    PushL = [Temp || Temp = #arena_elite_rank{rank = Rank} <- L, Rank<101 andalso Rank>0],
%%    sys_conn:pack_send(24910, {MyRank, PushL}).

%% @doc 获取历史排行数据
-spec push_old_rank_info(#role{}, pos_integer(), pos_integer(), pos_integer(), pos_integer()) -> ok.
push_old_rank_info(#role{id = Id, m_arena_elite = #m_arena_elite{lev = EliteLev, score = ScoreT, old_rank = OldRanks}}, Period, Start, End, ZoneId) ->
    {RankList, MyRank, MyEliteLev, MyScore, MaxZoneId} =
    case arena_elite_mgr:check_open() of
        {ok, _StateName, _Ts, _TimeOut, Period} ->
            {[], 0, 1, 1000, 1};
%%            case ets:select(arena_elite_rank, ets:fun2ms(fun(ArenaRank = #arena_elite_rank{rank = Rank}) when Rank >= Start andalso Rank =< End -> ArenaRank end)) of
%%                Temp when is_list(Temp) ->
%%                    RankT = arena_elite_mgr:get_role_ranks(Id),
%%                    {Temp, RankT, EliteLev, arena_elite_data:get_all_score(EliteLev) + ScoreT, 1};
%%                _ -> {[], 0, 1, 1000, 1}
%%            end;
        _ ->
            ListT2 = arena_elite_mgr:get_ranks(Period),
            ListT = case lists:keyfind(ZoneId, 1, ListT2) of
                        false -> [];
                        {_, Temp} -> Temp
                    end,
            MyRankT =
                case lists:keyfind(Id, #arena_elite_rank.id, ListT) of
                         #arena_elite_rank{rank = Rank} ->
                             Rank;
                         _ -> 0
                end,
            {OldLevT, OldScore} = list_util:keyfind(Period, OldRanks, {1, 1000}),
            ZoneIds = [T || {T, _}<- ListT2, is_integer(T)],
            MaxZoneIdT = case ZoneIds of
                             [] -> 1;
                             _ -> lists:max(ZoneIds)
                         end,
            {ListT, MyRankT, OldLevT, OldScore, MaxZoneIdT}
    end,
    PushL = lists:keysort(#arena_elite_rank.rank, [Temp || Temp = #arena_elite_rank{rank = Rank} <- RankList, Rank=<End andalso Rank>=Start]),

    sys_conn:pack_send(24911, {MyRank, MyEliteLev, MyScore, Period, PushL, ZoneId, MaxZoneId}).

%% @doc 购买匹配次数
-spec buy_count(#role{}) -> ok.
buy_count(Role = #role{m_vip = #m_vip{lev = VipLev}, m_arena_elite = #m_arena_elite{day_buy_count = DayBuyCount, max_day_buy_count = MaxDayBuyCount}}) ->
    case check_combat(Role) of
        {false, Msg} ->
            {false, Msg};
        _ ->
            case DayBuyCount >= MaxDayBuyCount of
                true ->
                    {false, ?T("购买次数已达上限")};
                _ ->
                    case arena_elite_data:get_buy_count(DayBuyCount + 1) of
                        {Expend, NeedVipLev} when VipLev >= NeedVipLev ->
                            Loss = format:val_to_loss(Expend, arena_elite),
                            case role_gain:do(Role, Loss) of
                                {ok, NRole = #role{m_arena_elite = MArenaElite = #m_arena_elite{day_combat_count = Count}}} ->
                                    log:log_gain(Loss, Role, NRole, ?LS("精英赛购买匹配次数"), util:fbin(?T("精英赛购买匹配次数~w"), [DayBuyCount + 1])),
                                    NewCount = Count + 1,
                                    NewBuyCount = DayBuyCount + 1,
                                    NewMArenaElite = MArenaElite#m_arena_elite{day_combat_count = NewCount, day_buy_count = NewBuyCount},
                                    {ok, NRole#role{m_arena_elite = NewMArenaElite}, NewCount, NewBuyCount};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        _ ->
                            {false, ?T("购买次数已达上限")}
                    end
            end
    end.

%% @doc 领取段位奖励
-spec get_lev_award(#role{}, pos_integer()) -> ok.
get_lev_award(Role = #role{m_arena_elite = #m_arena_elite{lev_reward = LevReward}}, Lev) ->
    case lists:keyfind(Lev, 1, LevReward) of
        {Lev, 0} ->
            {false, ?T("该段位奖励未达成")};
        {Lev, 2} ->
            {false, ?T("该段位奖励已领取")};
        {Lev, 1} ->
            case arena_elite_data:get_lev_award(Lev) of
                Award when is_list(Award) ->
                    Gain = format:val_to_gain(Award, get_lev_award),
                    case role_gain:do_notice(Role, Gain) of
                        {ok, NRole = #role{m_arena_elite = MArenaElite}} ->
                            log:log_gain(Gain, Role, NRole, ?LS("精英赛段位奖励领取"), util:fbin(?T("精英赛段位奖励领取~w"), [Lev])),
                            NewLevReward = lists:keyreplace(Lev, 1, LevReward, {Lev, 2}),
                            NewRole = NRole#role{m_arena_elite = MArenaElite#m_arena_elite{lev_reward = NewLevReward}},
                            {ok, NewRole, NewLevReward};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("不存在的奖励")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 请求阵法类型
-spec get_formation_sys(#role{}, pos_integer()) -> {ok, #role{}, list()}.
get_formation_sys(R = #role_robot{arena_elite_defens = Defens}, Type) ->
    case lists:keyfind(Type, #m_arena_elite_defens.type, Defens) of
        #m_arena_elite_defens{formations = Formations} ->
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(R, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            case [1 || E <- PushFormations, element(3, E) =/= []] of 
                [_ | _] ->
                    {ok, R, PushFormations};
                _ ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(R),
                    Formations1 = [{1, FormationType, PosInfo, HallowsId}],
                    NewDefens = lists:keystore(Type, #m_arena_elite_defens.type, Defens, #m_arena_elite_defens{type = Type, formations = Formations1}),
                    PushFormations1 = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(R, IdT) =/= false], HallowsIdT}
                                      || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations1],
                    {ok, R#role_robot{arena_elite_defens = NewDefens}, PushFormations1} 
            end;
        _ when Type == ?m_arena_elite_defens_normal ->
            #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(R),
            Formations = [{1, FormationType, PosInfo, HallowsId}],
            NewDefens = lists:keystore(Type, #m_arena_elite_defens.type, Defens, #m_arena_elite_defens{type = Type, formations = Formations}),
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(R, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            {ok, R#role_robot{arena_elite_defens = NewDefens}, PushFormations};
        _ ->
            {ok, R2 = #role_robot{arena_elite_defens = Defens2}, Formations} = get_formation_sys(R, ?m_arena_elite_defens_normal),
            NewDefens = lists:keystore(Type, #m_arena_elite_defens.type, Defens2, #m_arena_elite_defens{type = Type, formations = Formations}),
            PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(R, IdT) =/= false], HallowsIdT}
                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
            {ok, R2#role_robot{arena_elite_defens = NewDefens}, PushFormations}
    end;
get_formation_sys(Role = #role{m_arena_elite = ArenaElite = #m_arena_elite{defens = Defens}}, Type) ->
    Isking = get_is_king(Role),
    case check_open(Role) of
        {ok, StateName, _, _, _} when Type == 2 andalso StateName =/= second_king ->
            {ok, Role, []};
        {ok, StateName, _, _, _} when Type == 2 andalso StateName == second_king andalso Isking == ?false ->
            {ok, Role, []};
%%        {ok, StateName, _, _, _} when Type == 1 andalso StateName == second_king andalso Isking == ?true ->
%%            {ok, Role, []};
        {ok, StateName, _, _, _} when StateName =/=idle ->
            case lists:keyfind(Type, #m_arena_elite_defens.type, Defens) of
                #m_arena_elite_defens{formations = Formations} ->
                    PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
                    case [1 || E <- PushFormations, element(3, E) =/= []] of
                        [_ | _] ->
                            {ok, Role, PushFormations};
                        _ ->
                            #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
                            Formations1 = [{1, FormationType, PosInfo, HallowsId}],
                            NewDefens = lists:keystore(Type, #m_arena_elite_defens.type, Defens, #m_arena_elite_defens{type = Type, formations = Formations1}),
                            NewArenaElite = ArenaElite#m_arena_elite{defens = NewDefens},
                            PushFormations1 = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                                || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations1],
                            {ok, Role#role{m_arena_elite = NewArenaElite}, PushFormations1}
                    end;
                _ when Type == ?m_arena_elite_defens_normal ->
                    #formation_lineup{pos_info = PosInfo, type = FormationType, hallows_id = HallowsId} = formation_lib:query_formation_info_without_resonate(Role),
                    Formations = [{1, FormationType, PosInfo, HallowsId}],
                    NewDefens = lists:keystore(Type, #m_arena_elite_defens.type, Defens, #m_arena_elite_defens{type = Type, formations = Formations}),
                    NewArenaElite = ArenaElite#m_arena_elite{defens = NewDefens},
                    PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
                    {ok, Role#role{m_arena_elite = NewArenaElite}, PushFormations};
                _ ->
                    {ok, Role2 = #role{m_arena_elite = NArenaElite = #m_arena_elite{defens = Defens2}}, Formations} = get_formation_sys(Role, ?m_arena_elite_defens_normal),
                    NewDefens = lists:keystore(Type, #m_arena_elite_defens.type, Defens2, #m_arena_elite_defens{type = Type, formations = Formations}),
                    NewArenaElite = NArenaElite#m_arena_elite{defens = NewDefens},
                    PushFormations = [{OrderT, FormationTypeT, [Temp || Temp = #formation_pos{id = IdT}<- PosInfoT, partner_lib:get_partner(Role, IdT) =/= false], HallowsIdT}
                        || {OrderT, FormationTypeT, PosInfoT, HallowsIdT} <- Formations],
                    {ok, Role2#role{m_arena_elite = NewArenaElite}, PushFormations}
            end;
        _ ->
            {ok, Role, []}
    end.

%% @doc 设置阵法类型
-spec set_formation_sys(#role{}, pos_integer(), list()) -> {ok, #role{}} | {false, binary()}.
%%set_formation_sys(#role{m_arena_elite = #m_arena_elite{rival_info = [_|_]}}, _Type, _Formations) ->
%%    {false, ?T("已匹配对手，不能再次布阵")};
set_formation_sys(Role = #role{m_arena_elite = ArenaElite = #m_arena_elite{defens = Defens, rival_info = RivalInfo}}, Type, Formations) ->
    CanSetFotmation =
    case get(arena_elite_is_in_combat) of
        true -> true;
        _ when RivalInfo == [] -> true;
        _ -> false
    end,
    case CanSetFotmation of
        true ->
            case check_can_set(Role, Type, Formations) of
                {false, Msg} ->
                    {false, Msg};
                {ok, NFormations} ->
                    NewDefens = lists:keystore(Type, #m_arena_elite_defens.type, Defens, #m_arena_elite_defens{type = Type, formations = NFormations}),
                    NewArenaElite = ArenaElite#m_arena_elite{defens = NewDefens},
                    NewRole = Role#role{m_arena_elite = NewArenaElite},
                    arena_elite_mirror:update_mirror(NewRole),
                    {ok, NewRole}
            end;
        _ ->
            {false, ?T("已匹配对手，不能再次布阵")}
    end.

check_can_set(_, _, []) -> {false, ?T("至少需要布置一个英雄")};
check_can_set(Role = #role{}, ?m_arena_elite_defens_normal, [{Order, FormationType, PosInfo, HallowsId}]) ->
    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
        {false, Reason} ->
            {false, Reason};
        {ok, []} ->
            {false, ?T("至少需要上阵一个英雄")};
        {ok, NewPosInfo} ->
%%            Power = partner_lib:get_power(Role, [PId || #formation_pos{id = PId} <- NewPosInfo]),
%%            case Power < MaxPower * 0.5 of
%%                true -> {false, ?T("参赛阵容战力不能低于历史最高阵容战力太多哦")};
%%                _ ->
                    {ok, [{Order, FormationType, NewPosInfo, HallowsId}]}
%%            end
    end;
check_can_set(_Role, ?m_arena_elite_defens_normal, Formations) when length(Formations) > 1 -> {false, ?T("常规赛最多布置1个队伍")};
check_can_set(_Role, ?m_arena_elite_defens_king, Formations) when length(Formations) > 2 -> {false, ?T("王者赛最多布置2个队伍")};
check_can_set(Role, ?m_arena_elite_defens_king, Formations) ->
    LimitHallowsId = arena_elite_data:get_constant(second_team_open_condition),
    case lists:keyfind(2, 1, Formations) of
        {_Order, _FormationType, [_|_], _HallowsId} ->
            case hallows_look:get_look(Role, LimitHallowsId) of
                #hallows_looks{} ->
                    case check_formations(Role, Formations, [], 0) of
                        {false, Msg} ->
                            {false, Msg};
                        {ok, NFormations} ->
                            {ok, NFormations}
                    end;
                _ ->
                    {false, ?T("解锁指定神器幻化外观才可开启该编队的使用")}
            end;
        _ ->
            case check_formations(Role, Formations, [], 0) of
                {false, Msg} ->
                    {false, Msg};
                {ok, NFormations} ->
                    {ok, NFormations}
            end
    end.
check_formations(#role{}, [], L, _MaxPower) ->
    case [{Order, FormationType, NewPosInfo, HallowsId} || {Order, FormationType, NewPosInfo, HallowsId} <- L, NewPosInfo =/= []] of
        [] -> {false, ?T("至少需要上阵一个英雄")};
        _ ->
%%            case MaxPower < MaxPower2 * 0.5 of
%%                true -> {false, ?T("参赛阵容战力不能低于历史最高阵容战力太多哦")};
%%                _ ->
                    {ok, L}
%%            end
    end;
check_formations(Role, [{Order, FormationType, PosInfo, HallowsId}|Formations], L, MaxPower) ->
    case lists:keymember(HallowsId, 4, L)  of
        true when HallowsId =/= 0 -> {false, ?T("不同队伍不能共用同一神器")};
        _ ->
            AllPos = lists:flatten([NPosInfo || {_, _, NPosInfo, _} <- L]),
            case check_pos_info(PosInfo, AllPos) of
                {false, Msg} -> {false, Msg};
                _ ->
                    case formation:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
                        {false, Reason} ->
                            {false, Reason};
                        {ok, NewPosInfo} ->
                            Power = partner_lib:get_power(Role, [PId || #formation_pos{id = PId} <- NewPosInfo]),
                            check_formations(Role, Formations, [{Order, FormationType, NewPosInfo, HallowsId}|L], max(Power, MaxPower))
                    end
            end
    end.
check_pos_info([], _AllPos) -> ok;
check_pos_info([{_Pos, Id} | PosInfo], AllPos) ->
    case lists:keymember(Id, #formation_pos.id, AllPos) of
        true -> {false, ?T("同一伙伴不能在多个队伍上阵")};
        _ ->
            check_pos_info(PosInfo, AllPos)
    end.

%% @doc 获取精英赛赛季最高战力
-spec get_sys_formation_power(#role{}) -> pos_integer().
get_sys_formation_power(Role) ->
    Type = case get_is_king(Role) of
        ?true -> ?m_arena_elite_defens_king;
        _ -> ?m_arena_elite_defens_normal
    end,
    {ok, _, Formations} = get_formation_sys(Role, Type),
    case Formations of
        [_|_] -> lists:max([partner_lib:get_power(Role, [PId || #formation_pos{id = PId} <- PosInfo]) || {_, _, PosInfo, _} <- Formations]);
        _ -> 0
    end.

%% @doc 获取精英赛赛季最高星数
-spec get_sys_formation_star(#role{}) -> pos_integer().
get_sys_formation_star(Role) ->
    Type = case get_is_king(Role) of
               ?true -> ?m_arena_elite_defens_king;
               _ -> ?m_arena_elite_defens_normal
           end,
    {ok, _, Formations} = get_formation_sys(Role, Type),
    case Formations of
        [_|_] ->
            lists:max([partner_lib:get_partner_star(Role, [PId || #formation_pos{id = PId} <- PosInfo]) || {_, _, PosInfo, _} <- Formations]);
        _ -> arena_elite_data:get_constant(strength_var3)
    end.

%% @doc 获取所有在精英段位赛的伙伴id
-spec get_formation_ids(#role{}) -> pos_integer().
get_formation_ids(Role) ->
    case check_open(Role) of
        {false, _Msg} -> [];
        {ok, idle, _Ts, _TimeOut, _Period} -> [];
        _ ->
            Formations = case get_is_king(Role) of
                             ?true ->
                                 {ok, _, Formations1} = get_formation_sys(Role, ?m_arena_elite_defens_king),
                                 {ok, _, Formations2} = get_formation_sys(Role, ?m_arena_elite_defens_normal),
                                 Formations1 ++ Formations2;
                             _ ->
                                 {ok, _, Formations1} = get_formation_sys(Role, ?m_arena_elite_defens_normal),
                                 Formations1
                         end,
            PosInfos = lists:flatten([PosInfo || {_, _, PosInfo, _} <- Formations]),
            [PId || #formation_pos{id = PId} <- PosInfos]
    end.

do_calc_new_lev(Period, NewPeriod, Lev) when NewPeriod > Period ->
    NewLev = arena_elite_data:get_ref_lev(Lev),
    do_calc_new_lev(Period + 1, NewPeriod, NewLev);
do_calc_new_lev(_Period, _NewPeriod, Lev) -> 
    Lev.

%% 新赛季玩家数据初始化
init_new_period(Role = #role{m_arena_elite = MArenaElite = #m_arena_elite{period = Period, lev = Lev, log = Log, score = Score, old_rank = OldRank}}, NewPeriod) ->
%%    NewLev = arena_elite_data:get_ref_lev(Lev),
    NewLev = do_calc_new_lev(Period, NewPeriod, Lev),
    NewOldRank = case NewPeriod =< 1 of
                     true -> [];
                     _ -> lists:keystore((NewPeriod-1), 1, OldRank, {NewPeriod-1, {Lev, Score}})
                 end,
    NewLog = util:if_true(NewPeriod =< 1, [], Log),
    NewMArenaElite = MArenaElite#m_arena_elite{
        lev = NewLev,
        score = 0,
        period = NewPeriod,
        init_lev = NewLev,

        day_combat_count = arena_elite_data:get_constant(match_count),
        day_buy_count = 0,
        frist_ref_time = 0,
        ref_count = 0,
        match_cd_time = 0,

        had_combat_num = 0,

        is_skip = 0,

        lev_reward = init_arward(NewLev),
        promoted_info = [],
        old_rank = NewOldRank,
        log = NewLog,
        rival_info = [],
        max_day_buy_count = arena_elite_data:get_constant(buy_count)
    },
    Now = date:unixtime(),
    ArenaElitePower = get_sys_formation_power(Role),
    MaxStar = get_sys_formation_star(Role),
    Role#role{m_arena_elite = NewMArenaElite, arena_elite_power_time = Now, arena_elite_power = ArenaElitePower, arena_elite_max_star = MaxStar}.

%% 初始化段位奖励
init_arward(NewLev) ->
    [{Lev, 0} || Lev <- arena_elite_data:get_all_award_ids(), Lev >= NewLev andalso Lev > 1].

%% 获取精英赛战斗状态
get_arena_elite_state() ->
    case sys_env:get(arena_elite_open_state) of
        {Ts, TimeOutT, StateT} ->
            {Ts, TimeOutT, StateT};
        _ ->
            NextOpenTime = arena_elite_data:get_constant(open_time),
            TimeOutT = date:next_diff(NextOpenTime) * 1000,
            {0, TimeOutT, idle}
    end.
