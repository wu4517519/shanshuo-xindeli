%%----------------------------------------------------
%% 巅峰冠军赛
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_peak_champion_lib).
-export([
    init/0
    ,login/1
    ,do_extract_join_role/1
    ,update_role_defense/1
    ,score_match/2
    ,champion_match/3
    ,champion_match2/3
    ,champion_match3/3
    ,gen_next_champion_pk/1

    ,step_round_combat_pos/2

    ,get_defense/1

    ,do_combat/4
    ,combat_over/11
]).
-include("common.hrl").
-include("role.hrl").
-include("arena_cluster.hrl").
-include("sprite.hrl").
-include("partner.hrl").
-include("formation.hrl").
-include("combat.hrl").
-include("arena_champion.hrl").
-include("replay_hall.hrl").
-include("arena_peak_champion.hrl").
-include("guild_skill.hrl").

init() -> #m_arena_peak_champion{}.

%% @doc 登录
login(Role = #role{m_arena_peak_champion = M = #m_arena_peak_champion{zone_id = PointTime, old_periods = PointInfo}}) ->
    Now = date:unixtime(),
    case Now >= PointTime of
        true ->
            NewM = M#m_arena_peak_champion{zone_id = Now + date:next_diff({5,59,59}), old_periods = [{1, 0}, {2, 0}]},
            {ok, Role#role{m_arena_peak_champion = NewM}};
        _ ->
            {ok, Role}
    end.

update_period(Role = #role{m_arena_peak_champion = M = #m_arena_peak_champion{period = OldPeriod}}) ->
    L = sys_env:get(arena_peak_champion_period, []),
    {Period, _MaxZoneId} = case lists:reverse(lists:sort(1, L)) of
                              [{PeriodT, MaxZoneIdT} | _] -> {PeriodT, MaxZoneIdT};
                              _ -> {0, 0}
                          end,
    case OldPeriod == Period of
        true ->
            {ok, Role};
        _ ->
            []
    end.

%% @doc 战斗计算
do_combat(R = #peak_champion_pk{}, MainId, IsGuess, ApplyArge) ->
    do_combat(1, 1, 1, R, MainId, IsGuess, ApplyArge).
do_combat(Round, APos, BPos, #peak_champion_pk{id = Id, step = Step, round = PRound}, MainId, _IsGuess, ApplyArge) when APos> 3 orelse BPos > 3 orelse Round > 3 ->
    {WinCount, LoseCount} = util:get({Step, PRound, Id, arena_peak_win_count}, {0, 0}),
    {ReplayLists, AstatInfo, BStaeInfo} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
    erase({Step, PRound, Id, arena_peak_win_count}),
    erase({Step, PRound, Id, arena_peak_replay_info}),
    Result = util:if_true(WinCount > LoseCount, ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE),
    if
        WinCount == 0, LoseCount == 0 ->
            case ApplyArge of
                {score, _, _} ->
                    cluster_lib:cast(MainId, arena_peak_champion_mgr, apply, [{arena_peak_champion_mgr, async_fun_combat_over, [?COMBAT_RESULT_WIN, [], [], [], ApplyArge]}]);
                _ -> ok
            end;
        true ->
            cluster_lib:cast(MainId, arena_peak_champion_mgr, apply, [{arena_peak_champion_mgr, async_fun_combat_over, [Result, ReplayLists, AstatInfo, BStaeInfo, ApplyArge]}])
    end;
do_combat(Round, APos, BPos, R = #peak_champion_pk{id = Id, a_power = Power1, b_power = Power2, a_name = Name, step = Step,b_name = TarName, round = PRound}, MainId, IsGuess, ApplyArge) ->
    {AFormationType, AtkList} = gen_fight_objects(R, a, Round),
    {BFormationType, DefList} = gen_fight_objects(R, b, Round),
    {WinCount, LoseCount} = util:get({Step, PRound, Id, arena_peak_win_count}, {0, 0}),
    if
        AtkList == [], DefList == [], Power1 >= Power2 ->
            {ReplayLists, AStatInfos, BStatInfos} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
            RoundResultInfo = #arena_peak_result_info{
                order = Round
                ,time = date:unixtime()
                ,ret = 1
                ,round = 0
                ,a_end_hp = 0
                ,b_end_hp = 0
                ,replay_info = {0, <<>>}
            },
            NReplayLists = [RoundResultInfo | ReplayLists],
            put({Step, PRound, Id, arena_peak_replay_info}, {NReplayLists, AStatInfos, BStatInfos}),
            put({Step, PRound, Id, arena_peak_win_count}, {WinCount + 1, LoseCount}),
            do_combat(Round + 1, APos + 1, BPos + 1, R, MainId, IsGuess, ApplyArge);
        AtkList == [], DefList == [] ->
            {ReplayLists, AStatInfos, BStatInfos} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
            RoundResultInfo = #arena_peak_result_info{
                order = Round
                ,time = date:unixtime()
                ,ret = 2
                ,round = 0
                ,a_end_hp = 0
                ,b_end_hp = 100
                ,replay_info = {0, <<>>}
            },
            NReplayLists = [RoundResultInfo | ReplayLists],
            put({Step, PRound, Id, arena_peak_replay_info}, {NReplayLists, AStatInfos, BStatInfos}),
            put({Step, PRound, Id, arena_peak_win_count}, {WinCount, LoseCount + 1}),
            do_combat(Round + 1, APos + 1, BPos + 1, R, MainId, IsGuess, ApplyArge);
        AtkList == [] -> %% 进攻方没有下一场战斗的数据 则本轮输
            {ReplayLists, AStatInfos, BStatInfos} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
            RoundResultInfo = #arena_peak_result_info{
                order = Round
                ,time = date:unixtime()
                ,ret = 2
                ,round = 0
                ,a_end_hp = 0
                ,b_end_hp = 100
                ,replay_info = {0, <<>>}
            },
            NReplayLists = [RoundResultInfo | ReplayLists],
            put({Step, PRound, Id, arena_peak_replay_info}, {NReplayLists, AStatInfos, BStatInfos}),
            put({Step, PRound, Id, arena_peak_win_count}, {WinCount, LoseCount + 1}),
            do_combat(Round + 1, APos + 1, BPos + 1, R, MainId, IsGuess, ApplyArge);
        DefList == [] -> %% 防守方没有下一场战斗的数据 则本轮赢
            {ReplayLists, AStatInfos, BStatInfos} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
            RoundResultInfo = #arena_peak_result_info{
                order = Round
                ,time = date:unixtime()
                ,ret = 1
                ,round = 0
                ,a_end_hp = 0
                ,b_end_hp = 0
                ,replay_info = {0, <<>>}
            },
            NReplayLists = [RoundResultInfo | ReplayLists],
            put({Step, PRound, Id, arena_peak_replay_info}, {NReplayLists, AStatInfos, BStatInfos}),
            put({Step, PRound, Id, arena_peak_win_count}, {WinCount + 1, LoseCount}),
            do_combat(Round + 1, APos + 1, BPos + 1, R, MainId, IsGuess, ApplyArge);
        true ->
            ReplayInfo0 = replay_hall:convert(#replay_info{ext = [{is_guess, IsGuess}]}, a, R, #{formation_type => AFormationType}),
            ReplayInfo1 = replay_hall:convert(ReplayInfo0, b, R, #{formation_type=>BFormationType}),
            ReplayInfo = ReplayInfo1#replay_info{sec_type = 100 + Round},
            Args = #{on_role_combat_end => {?MODULE, combat_over, [Round, APos, BPos, R, MainId, IsGuess, ApplyArge]}, is_robot => 1,
                target_role_name => TarName, formation => [{?COMBAT_GROUP_A, AFormationType, 0}, {?COMBAT_GROUP_B, BFormationType, 0}],
                ext_args => [{save_replay,true}], replay_info => ReplayInfo, attack_power => Power1, defend_power => Power2},
            CombatRoles = [#combat_role{id = {0,sys_env:get(server_id)}, name = Name, pid = self()}],
            case combat_lib:start_pk(?COMBAT_TYPE_ARENA_PEAK_CHAMPION, AtkList, DefList, CombatRoles, Args) of
                {ok, _CombatPid} ->
                    ok;
                {false, Err} ->
                    ?ERR("巅峰冠军进战斗失败:~w", [{R, Round, APos, BPos, Err}]),
                    {ReplayLists, _AStatInfos, _BStatInfos} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
                    case ApplyArge of
                        {score, _, _} ->
                            cluster_lib:cast(MainId, arena_peak_champion_mgr, apply, [{arena_peak_champion_mgr, async_fun_combat_over, [?COMBAT_RESULT_WIN, [], [], [], ApplyArge]}]);
                        _ -> ok
                    end,
                    [combat_replay_mgr:dec_replay_reference(DelReplayId) || {_, _, DelReplayId}<- ReplayLists],
                    erase({Step, PRound, Id, arena_peak_win_count}),
                    erase({Step, PRound, Id, arena_peak_replay_info}),
                    ok
            end
    end.
%% 战斗结束回调处理
combat_over(_Name, _State, _Combat, #combat_result{result = Result, action_count = ActionCount, replay_info = ReplayInfoT, a_stat_info = AStatInfo, b_stat_info = BStatInfo}
    ,Round, APos, BPos, R = #peak_champion_pk{id = Id, step = Step, round = PRound}, MainId, IsGuess, ApplyArge) ->
    ReplayInfo = [{ReplayIdT, ReplaySIdT} || {ReplaySIdT, ReplayIdT} <- ReplayInfoT],
    [ReplayId | _] = ReplayInfo,
    {OldWinCount, OldLose} = util:get({Step, PRound, Id, arena_peak_win_count}, {0, 0}),
    {WinCount, Lose} =
        case Result == ?COMBAT_RESULT_WIN of
            true ->
                {OldWinCount + 1, OldLose};
            _ ->
                {OldWinCount, OldLose + 1}
        end,
    put({Step, PRound, Id, arena_peak_win_count}, {WinCount, Lose}),
    {ReplayLists, AStatInfos, BStatInfos} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
    RoundResult = util:if_true(Result == ?COMBAT_RESULT_WIN, 1, 2),

    AEndHp = to_p_list(AStatInfo),
    BEndHp = to_p_list(BStatInfo),
    RoundResultInfo = #arena_peak_result_info{
        order = Round
        ,time = date:unixtime()
        ,ret = RoundResult
        ,round = ActionCount
        ,a_end_hp = AEndHp
        ,b_end_hp = BEndHp
        ,replay_info = ReplayId
    },
    NReplayLists = [RoundResultInfo | ReplayLists],
    NewAstatInfo = merge_stat_info(AStatInfos, AStatInfo),
    NewBstatInfo = merge_stat_info(BStatInfos, BStatInfo),
    put({Step, PRound, Id, arena_peak_replay_info}, {NReplayLists, NewAstatInfo, NewBstatInfo}),
    combat_replay_mgr:acc_replay_reference(ReplayId),
    if
        WinCount >= 2 orelse Lose >= 2 ->
            do_combat_over(R, MainId, ApplyArge);
        true ->
            do_combat(Round + 1, APos + 1, BPos + 1, R, MainId, IsGuess, ApplyArge)
    end.
to_p_list(StatInfo) ->
    Fun = fun(#{hp := Hp, hp_max := HpMax}, {Acc1, Acc2}) ->
        {Acc1+Hp, Acc2+HpMax}
    end,
    {AllHp, AllMaxHp} = lists:foldl(Fun, {0, 0}, StatInfo),
    util:ceil(AllHp*100/AllMaxHp).
merge_stat_info(StatInfos, StatInfo) ->
    StatInfos ++ [#{object_id => Id, hurt => Hurt, curt => Curt, be_hurt => BeHurt} || #{object_id := Id, hurt := Hurt, curt := Curt, be_hurt := BeHurt} <- StatInfo].
do_combat_over(#peak_champion_pk{id = Id, step = Step, round = PRound}, MainId, ApplyArge) ->
    {WinCount, LoseCount} = util:get({Step, PRound, Id, arena_peak_win_count}, {0, 0}),
    {ReplayLists, AstatInfo, BStaeInfo} = util:get({Step, PRound, Id, arena_peak_replay_info}, {[], [], []}),
    erase({Step, PRound, Id, arena_peak_win_count}),
    erase({Step, PRound, Id, arena_peak_replay_info}),
    Result = util:if_true(WinCount > LoseCount, ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE),
    if
        WinCount == 0, LoseCount == 0 ->
            case ApplyArge of
                {score, _, _} ->
                    cluster_lib:cast(MainId, arena_peak_champion_mgr, apply, [{arena_peak_champion_mgr, async_fun_combat_over, [?COMBAT_RESULT_WIN, [], [], [], ApplyArge]}]);
                _ -> ok
            end;
        true ->
            cluster_lib:cast(MainId, arena_peak_champion_mgr, apply, [{arena_peak_champion_mgr, async_fun_combat_over, [Result, ReplayLists, AstatInfo, BStaeInfo, ApplyArge]}])
    end.

gen_fight_objects(#peak_champion_pk{a_defense = Defense, a_lev = Lev, a_id = RoleId, a_sprite_lev = SpriteLev, a_sprite_attr = SpriteAttr, a_sprites = ASprites, a_sprites_list = SpritesList, a_break_groups = ABreakGroups}, a, Round) ->
    Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
    Role = Role0#role{lev = Lev},
    case lists:keyfind(Round, #arena_peak_role_defense.order, Defense) of
        #arena_peak_role_defense{formation_type = FormationType, plist = PartnerDefense = [_|_], hallows_id = HallowsId, hallows_lev = HallowsLev, hallows_skill_lev = HallowsSkillLev, hallows_look_id = HallowsLookId, hallows_all_look_ids = AllLooksIds
            ,hallows_lucky = HallowsLucky, hallows_seal = HallowsSeal, hallows_refine = HallowsRefine} ->
            NewSprites =
                case lists:keyfind(Round, 1, SpritesList) of
                    {Round, Sprites} ->
                        Sprites;
                    _ ->
                        ASprites
                end,
            AtkList = sprite_tree:gen_fight_object(Lev, SpriteLev, SpriteAttr, NewSprites)
                ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowsRefine)
                ++ [gen_def_fight_objects_(PartnerInfo, FormationType, RoleId, Role) || PartnerInfo <- PartnerDefense],
            AtkList1 = combat_attr:calc(AtkList, ?COMBAT_TYPE_ARENA_PEAK_CHAMPION, ABreakGroups),
            {FormationType, AtkList1};
        _ ->
            {1, []}
    end;
gen_fight_objects(#peak_champion_pk{b_defense = Defense, b_lev = Lev, b_id = RoleId, b_sprite_lev = SpriteLev, b_sprite_attr = SpriteAttr, b_sprites = BSprites, b_sprites_list = SpritesList, b_break_groups = BBreakGroups}, b, Round) ->
    Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
    Role = Role0#role{lev = Lev},
    case lists:keyfind(Round, #arena_peak_role_defense.order, Defense) of
        #arena_peak_role_defense{formation_type = FormationType, plist = PartnerDefense = [_|_], hallows_id = HallowsId, hallows_lev = HallowsLev, hallows_skill_lev = HallowsSkillLev, hallows_look_id = HallowsLookId, hallows_all_look_ids = AllLooksIds
            ,hallows_lucky = HallowsLucky, hallows_seal = HallowsSeal, hallows_refine = HallowsRefine} ->
            NewSprites =
                case lists:keyfind(Round, 1, SpritesList) of
                    {Round, Sprites} ->
                        Sprites;
                    _ ->
                        BSprites
                end,
            AtkList = sprite_tree:gen_fight_object(Lev, SpriteLev, SpriteAttr, NewSprites)
            ++ hallows_lib:gen_def_fight_object(HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, AllLooksIds, HallowsLucky, HallowsSeal, HallowsRefine)
                ++ [gen_def_fight_objects_(PartnerInfo, FormationType, RoleId, Role) || PartnerInfo <- PartnerDefense],
            AtkList1 = combat_attr:calc(AtkList, ?COMBAT_TYPE_ARENA_PEAK_CHAMPION, BBreakGroups),
            {FormationType, AtkList1};
        _ ->
            {1, []}
    end.

gen_def_fight_objects_(#arena_peak_role_partner{
    pos = Pos
    ,id = Id
    ,bid = Bid
    ,lev = Lev
    ,star = Star
    ,break_lev = BreakLev
    ,dower_skill = DowerSkill
    ,power = Power
    ,skin_id = SkinId
    ,attr = Attr
    ,set_skill = SetSkill
    ,ext = Ext
}, FormationType, RoleId, Role) ->
    ResonateLev  = maps:get(?FIGHT_OBJECT_EXTRA_RESNATE_LEV, Ext, 0),
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Pos1 = list_util:keyfind(Pos, FightPos),
    BaseData = #partner_base_data{} = partner_data:get_base(Bid),
    P0 = partner:init_partner(Role, BaseData, Id, Lev, Star),
    P = partner_lib:calc_attr(Role, P0#partner{break_lev = BreakLev, dower_skill = DowerSkill, resonate_lev = ResonateLev}),
    P1 = P#partner{all_attr = Attr, power = Power, lev = Lev, star = Star, break_lev = BreakLev, set_skills = SetSkill, use_skin = SkinId},
    FO1 = partner_lib:gen_fight_object(RoleId, 0, P1, combat_lib:is_leader(Pos), RoleId, ?true),
    FO1#fight_object{pos = Pos1}.

%% @doc 加载巅峰冠军赛初始化数据
-spec do_extract_join_role(role_id()) -> ok.
do_extract_join_role(MainId) ->
    RankList = sys_env:get(arena_peak_champione_data, []),
%%    RankList = arena_cluster_lib:list_rank(500),
    L = do_extract_join_role(RankList, []),
    cluster_lib:cast(MainId, arena_peak_champion_mgr, info, [{sync_role_init_data, L}]).
do_extract_join_role([], L) -> L;
do_extract_join_role([#arena_cluster_role{id = RoleId, rank = Rank, score = Score} | RankList], L) ->
    case role_robot:get_role(RoleId) of
        {ok, R = #role_robot{face_file = FaceFile, face_update_time = FaceUpdateTime, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr}, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}} ->
            PosInfos = get_defense(R),
            Power = lists:sum([PowerT ||#arena_peak_role_defense{power = PowerT} <- PosInfos]),
            {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION),
            {_, Sprites1} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, 1),
            {_, Sprites2} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, 2),
            {_, Sprites3} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, 3),
            ChampionRole = #arena_peak_champion_role{
                id = R#role_robot.id
                ,name = R#role_robot.name
                ,lev = R#role_robot.lev
                ,sex = R#role_robot.sex
                ,face_id = R#role_robot.face_id
                ,avatar_bid = R#role_robot.avatar_bid
                ,sprites = Sprites
                ,sprite_lev = SpriteLev
                ,sprites_attr = SpriteAttr
                ,defense = PosInfos

                ,old_rank = Rank
                ,old_score = Score
                ,power = Power

                ,face_file = FaceFile
                ,face_update_time = FaceUpdateTime
                ,sprites_list = [{1, Sprites1}, {2, Sprites2}, {3, Sprites3}]
                ,break_groups = BreakGroups
            },
            do_extract_join_role(RankList, [ChampionRole | L]);
        _ ->
            ?DEBUG("加载玩家失败:~w",[RoleId]),
            []
    end.
update_role_defense(R = #arena_peak_champion_role{id = {_, ?arena_cluster_champion_robot_srvid}}) -> skip;
update_role_defense(PeakRole = #arena_peak_champion_role{id = RoleId}) ->
    case role_robot:get_role(RoleId) of
        {ok, R = #role_robot{face_file = FaceFile, face_update_time = FaceUpdateTime, m_sprite_tree = #m_sprite_tree{all_attr = SpriteAttr}, m_guild_skill = #m_guild_skill{break_groups = BreakGroups}}} ->
            PosInfos = get_defense(R),
            Power = lists:sum([PowerT ||#arena_peak_role_defense{power = PowerT} <- PosInfos]),
            {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION),
            {_, Sprites1} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, 1),
            {_, Sprites2} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, 2),
            {_, Sprites3} = sprite_tree:get_sprite_lev(R, ?FORMATION_SYS_TYPE_ARENA_PEAK_CHAMPION, 3),
            ChampionRole = PeakRole#arena_peak_champion_role{
                name = R#role_robot.name
                ,lev = R#role_robot.lev
                ,sex = R#role_robot.sex
                ,face_id = R#role_robot.face_id
                ,avatar_bid = R#role_robot.avatar_bid
                ,sprites = Sprites
                ,sprite_lev = SpriteLev
                ,sprites_attr = SpriteAttr
                ,defense = PosInfos
                ,power = Power

                ,face_file = FaceFile
                ,face_update_time = FaceUpdateTime
                ,sprites_list = [{1, Sprites1}, {2, Sprites2}, {3, Sprites3}]
                ,break_groups = BreakGroups
            },
            d_ets_lib:save_d_ets(arena_peak_champion_role, ChampionRole);
        _ ->
            ?DEBUG("加载玩家失败:~w",[RoleId]),
            []
    end;
update_role_defense(_R) ->
    ?INFO("巅峰冠军赛加载数据失败:~w",[_R]),
    ok.
%% 获取阵容
get_defense(R = #role_robot{m_arena_peak_champion = #m_arena_peak_champion{defense = Defense}}) ->
    case Defense of
        [] ->
            init_defens(R);
        _ ->
            NDefense = do_del_dup_defense(Defense, []),
            [to_peak_def(R, Data) || Data <- NDefense]
    end.
do_del_dup_defense([], L) -> L;
do_del_dup_defense([{OrderId, FormationType, PosInfo, HallowsId, _} | Defense], L) ->
    do_del_dup_defense([{OrderId, FormationType, PosInfo, HallowsId} | Defense], L);
do_del_dup_defense([{OrderId, FormationType, PosInfo, HallowsId} | Defense], L) ->
    AllPos = lists:flatten([NPosInfo || {_, _, NPosInfo, _} <- L]),
    Fun = fun(F, Acc) ->
        case F of
            #formation_pos{id = Id} ->
                case lists:keyfind(Id, #formation_pos.id, AllPos) of
                    #formation_pos{} -> Acc;
                    _ -> [F | Acc]
                end;
            _ ->
                [F | Acc]
        end
    end,
    NewPosInfo = lists:foldl(Fun, [], PosInfo),
    do_del_dup_defense(Defense, [{OrderId, FormationType, NewPosInfo, HallowsId} | L]).

init_defens(R) ->
    {_, _, Defense} = arena_cluster:get_formation_sys(R, ?arena_cluster_formation_type_def),
    [to_peak_def(R, Data) || Data <- Defense].
to_peak_def(R, {OrderId, FormationType, PosInfo, HallowsId, _}) ->
    to_peak_def(R, {OrderId, FormationType, PosInfo, HallowsId});
to_peak_def(R, {OrderId, FormationType, PosInfo, HallowsId}) ->
    {HallowsId, HallowsLev, HallowsSkillLev, HallowsLookId, HallowsLookIds, HallowsLucky, HallowsSeal} = hallows_lib:get_hallows_info2(R, HallowsId),
    HallowRefine = hallows_lib:get_hallows_refine(R, HallowsId),
    PList = to_p_list(R, PosInfo, []),
    #arena_peak_role_defense{
        order = OrderId
        ,formation_type = FormationType
        ,hallows_id = HallowsId
        ,hallows_lev = HallowsLev
        ,hallows_skill_lev = HallowsSkillLev
        ,hallows_look_id = HallowsLookId
        ,hallows_lucky = HallowsLucky
        ,hallows_seal = HallowsSeal
        ,hallows_refine = HallowRefine
        ,hallows_all_look_ids = HallowsLookIds
        ,power = lists:sum([PowerT || #arena_peak_role_partner{power = PowerT} <- PList])
        ,plist = PList
    }.
to_p_list(_R, [], L) -> L;
to_p_list(R, [#formation_pos{pos = Pos, id = Id} | PosInfo], L) ->
    case partner_lib:get_partner(R, Id) of
        P = #partner{} ->
            PeakPartner = #arena_peak_role_partner{
                pos = Pos
                ,id = Id
                ,bid = P#partner.bid
                ,lev = P#partner.lev
                ,star = P#partner.star
                ,break_lev = P#partner.break_lev
                ,power = P#partner.power
                ,skin_id = P#partner.use_skin
                ,dower_skill = P#partner.dower_skill
                ,set_skill = P#partner.set_skills
                ,attr = P#partner.all_attr
                ,ext = #{?FIGHT_OBJECT_EXTRA_RESNATE_LEV => P#partner.resonate_lev}
            },
            to_p_list(R, PosInfo, [PeakPartner | L]);
        _ ->
            to_p_list(R, PosInfo, L)
    end.

%% @doc 选拔赛对手匹配
-spec score_match(#champion_state{}, atom) -> ok.
score_match(State, Type) ->
    put(pk_list, []),
    self() ! load_pk_info,
    L1 = ets:tab2list(arena_peak_champion_role),
    NewL1 =
    case Type == init of
        true ->
            do_init_rank(L1);
        _ ->
            L1
    end,
    L = util:keys_sort([#arena_peak_champion_role.power], NewL1),
    score_match_group(1, State, L).
score_match_group(N, State, L = [_ | _]) when N =< 8 ->
    {L1, L2} = lists:partition(fun(#arena_peak_champion_role{group = Group}) -> N =:= Group end, L),
    do_score_match_group(L1, L1, 1, State),
    score_match_group(N + 1, State, L2);
score_match_group(_N, _State, _L) ->
    ok.
do_score_match_group([], _L, _Rank, _State) ->
    ok;
do_score_match_group([R = #arena_peak_champion_role{id = Id} | T], L, Rank, State = #champion_state{round = Round}) ->
    AllNum = length(L),
    #{rank := {MinRio, MaxRio}} = arena_peak_champion_data:get_score_match({Round, Rank/AllNum * 1000}),
    MinRank = AllNum / 1000 * MinRio,
    MaxRank = AllNum / 1000 * MaxRio,
    PKRoleIds =
        case arena_peak_champion_db:get_pk(Id) of
            {ok, #peak_champion_pk{b_id = LastId, pk_rlist = PkList1}} -> [LastId | PkList1];
            _ -> []
        end,
    R2 = case do_score_match_find(L, MinRank, MaxRank, [get({matched,Id}),Id | PKRoleIds], [], 1) of
             undefined ->
                 ?ERR("根据配置无法匹配到玩家,id=~w rank=~w, min_rank=~w, max_rank=~w, round=~w pkroleid=~w", [Id, Rank, MinRank, MaxRank, Round, PKRoleIds]),
                 util:rand_list(L);
             GetR -> GetR
         end,
    PK = convert_pk(State, 1, 0, 0, 0, R, R2),
    d_ets_lib:save_ets(arena_peak_champion_pk, PK#peak_champion_pk{pk_rlist = PKRoleIds}),
    do_score_match_group(T, L, Rank + 1, State).
do_score_match_find([], _Min, _Max, _ExcludeRoleIds, L, _Rank) ->
    util:rand_list(L);
do_score_match_find([R = #arena_peak_champion_role{id = Id} | T], Min, Max, ExcludeRoleIds, L, Rank) when Rank >= Min andalso Rank =< Max ->
    case lists:member(Id, ExcludeRoleIds) of
        true ->  %% 排除对象
            do_score_match_find(T, Min, Max, ExcludeRoleIds, L, Rank + 1);
        false ->
            do_score_match_find(T, Min, Max, ExcludeRoleIds, [R | L], Rank + 1)
    end;
do_score_match_find([_ | T], Min, Max, ExcludeRoleIds, L, Rank) ->
    do_score_match_find(T, Min, Max, ExcludeRoleIds, L, Rank + 1).

%% 32/4强匹配处理
champion_match(Num, Group, State) ->
    put(pk_list, []),
    self() ! load_pk_info,
    RL0 = arena_peak_champion_db:list_rank(Num),
    RL = util:shuffle(RL0),
%%    {L1, L2} = lists:partition(fun(#arena_peak_champion_role{rank = Rank}) -> Rank rem 2 =:= 1 end, RL),

    [NR1, NR2, NR3, NR4, NR5, NR6, NR7, NR8] = lists:keysort(#arena_peak_champion_role.rank, RL0),
    {L1, L2} = {[NR1, NR2, NR4, NR3], [NR8, NR7, NR5, NR6]},

    ?INFO("获取~w强数据:~w:~w", [Num, length(L1), length(L2)]),
    do_champion_match(L1, L2, 1, State, [{Group, []}]).
do_champion_match([], [], _, _State, L) ->
    L;
do_champion_match(L1, L2, 9, State, L) ->
    do_champion_match(L1, L2, 1, State, [{length(L)+1, []} | L]);
do_champion_match([R1 = #arena_peak_champion_role{id = Id1, avatar_bid = AvaBid1, name = Name1, sex = Sex1, lev = Lev1, face_id = Face1, face_file = FaceFile1
    ,face_update_time = FaceUpdateTime1, power = MaxPower1} | T1], [R2 = #arena_peak_champion_role{id = Id2, avatar_bid = AvaBid2, name = Name2, sex = Sex2, face_id = Face2, lev = Lev2, power = MaxPower2, face_file = FaceFile2, face_update_time = FaceUpdateTime2} | T2], N, State, [{Group, L1} | T]) ->
    Ext1 = [{?peak_champion_32_pk_ext_face_file, FaceUpdateTime1, FaceFile1}],
    Ext2 = [{?peak_champion_32_pk_ext_face_file, FaceUpdateTime2, FaceFile2}],
    PK1 = #peak_champion_32_pk{id = Id1, name = Name1, lev = Lev1, sex = Sex1, face_id = Face1,avatar_bid = AvaBid1, pos = N, max_power = MaxPower1, ext = Ext1},
    PK2 = #peak_champion_32_pk{id = Id2, name = Name2, lev = Lev2, sex = Sex2, face_id = Face2,avatar_bid = AvaBid2, pos = N + 1, max_power = MaxPower2, ext = Ext2},
    d_ets_lib:save_ets(arena_peak_champion_pk, convert_pk(State, 1, Group, N, N + 1, R1, R2)),
    d_ets_lib:save_ets(arena_peak_champion_pk, convert_pk(State, 0, Group, N + 1, N, R2, R1)),
    do_champion_match(T1, T2, N + 2, State, [{Group, [PK2, PK1 | L1]} | T]).

%% 跨服64强匹配处理
champion_match2(Num, Group, State) ->
    put(pk_list, []),
    self() ! load_pk_info,
    GList = arena_peak_champion_data:get_64_group(),
    Fun = fun(Rank, Acc) ->
        case arena_peak_champion_db:rank_role(Rank) of
            {ok, R} -> [R | Acc];
            _ ->
                ?ERR("巅峰赛找不到排名数据：~w", [Rank]),
                Acc
        end
          end,
    RL = [{GroupT, lists:foldl(Fun, [], RankList)} || {GroupT, RankList} <- GList],

    ?INFO("获取~w强数据:~w", [Num, length(RL)]),
    do_champion_match2(RL, State, []).
do_champion_match2([], _State, L) ->
    L;
do_champion_match2([{Group, [R1, R2, R3, R4, R5, R6, R7, R8]} | Other], State, T) ->
    [NR1, NR2, NR3, NR4, NR5, NR6, NR7, NR8] = lists:keysort(#arena_peak_champion_role.rank, [R1, R2, R3, R4, R5, R6, R7, R8]),
    {T1, T2} = {[NR1, NR2, NR4, NR3], [NR8, NR7, NR5, NR6]},
    T3 = do_champion_match(T1, T2, 1, State, [{Group, []}]),
    do_champion_match2(Other, State, T3 ++ T).

%% 跨服256强匹配处理
champion_match3(Num, _, State) ->
    put(pk_list, []),
    self() ! load_pk_info,

    GList = arena_peak_champion_data:get_256_group(),
    Fun = fun(Rank, Acc) ->
        case arena_peak_champion_db:rank_role(Rank) of
            {ok, R} -> [R | Acc];
            _ ->
                ?ERR("巅峰赛找不到排名数据：~w", [Rank]),
                Acc
        end
    end,
    RL = [{GroupT, lists:foldl(Fun, [], RankList)} || {GroupT, RankList} <- GList],

    ?INFO("获取~w强数据:~w", [Num, length(RL)]),
    do_champion_match3(RL, State, []).
do_champion_match3([], _State, L) ->
    L;
do_champion_match3([{Group, [R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15, R16 ]} | Other], State, T) ->
    [NR1, NR2, NR3, NR4, NR5, NR6, NR7, NR8, NR9, NR10, NR11, NR12, NR13, NR14, NR15, NR16] = lists:keysort(#arena_peak_champion_role.rank, [R1, R2, R3, R4, R5, R6, R7, R8, R9, R10, R11, R12, R13, R14, R15, R16]),
    {T1, T2} = {[NR1, NR2, NR3, NR4, NR8, NR7, NR6, NR5], [NR16, NR15, NR14, NR13, NR9, NR10, NR11, NR12]},
    T3 = do_champion_match4(T1, T2, 1, State, [{Group, []}]),
    do_champion_match3(Other, State, T3 ++ T).

do_champion_match4([], [], _, _State, L) ->
    L;
do_champion_match4(L1, L2, 17, State, L) ->
    do_champion_match4(L1, L2, 1, State, [{length(L)+1, []} | L]);
do_champion_match4([R1 = #arena_peak_champion_role{id = Id1, name = Name1, avatar_bid = AvaBid1, sex = Sex1, lev = Lev1, face_id = Face1, face_file = FaceFile1, face_update_time = FaceUpdateTime1, power = MaxPower1} | T1], [R2 = #arena_peak_champion_role{id = Id2, avatar_bid = AvaBid2, name = Name2, sex = Sex2, face_id = Face2, face_file = FaceFile2, face_update_time = FaceUpdateTime2, lev = Lev2, power = MaxPower2} | T2], N, State, [{Group, L1} | T]) ->
    Ext1 = [{?peak_champion_32_pk_ext_face_file, FaceUpdateTime1, FaceFile1}],
    Ext2 = [{?peak_champion_32_pk_ext_face_file, FaceUpdateTime2, FaceFile2}],
    PK1 = #peak_champion_32_pk{id = Id1, name = Name1, lev = Lev1, sex = Sex1, face_id = Face1, avatar_bid = AvaBid1, pos = N, max_power = MaxPower1, ext = Ext1},
    PK2 = #peak_champion_32_pk{id = Id2, name = Name2, lev = Lev2, sex = Sex2, face_id = Face2, avatar_bid = AvaBid2, pos = N + 1, max_power = MaxPower2, ext = Ext2},
    d_ets_lib:save_ets(arena_peak_champion_pk, convert_pk(State, 1, Group, N, N + 1, R1, R2)),
    d_ets_lib:save_ets(arena_peak_champion_pk, convert_pk(State, 0, Group, N + 1, N, R2, R1)),
    do_champion_match4(T1, T2, N + 2, State, [{Group, [PK2, PK1 | L1]} | T]).

%% 生成PK信息
convert_pk(#champion_state{step = Step, round = Round}, IsGuess, Group, APos, BPos,
        #arena_peak_champion_role{id = Id, sprite_lev = SpriteLev, sprites = Sprites, sprites_attr = SpritesAttr, defense = Defense, name = Name, power = Power, lev = Lev, sex = Sex, face_id = Face, face_file = FaceFile1, face_update_time = FaceUpdateTime1, avatar_bid = AvatarId, robot_id = RobotId, sprites_list = SpritesList, break_groups = BreakGroups},
        #arena_peak_champion_role{id = Id2, sprite_lev = SpriteLev2, sprites = Sprites2, sprites_attr = SpritesAttr2, defense = Defense2, name = Name2, sex = Sex2, face_id = Face2, face_file = FaceFile2, face_update_time = FaceUpdateTime2, avatar_bid = AvatarId2, lev = Lev2, power = Power2, robot_id = RobotId2, sprites_list = SpritesList2, break_groups = BreakGroups2}) ->
    put({matched,Id2}, Id),
    put({pos,Group,APos}, Id), %% 快速转换索引
    put(pk_list, [Id | get(pk_list)]),
    #peak_champion_pk{
        id = Id,
        group = Group,
        is_guess = IsGuess,

        a_pos = APos,
        a_id = Id,
        a_name = Name,
        a_lev = Lev,
        a_power = Power,
        a_face = Face,
        a_avatar_id = AvatarId,
        a_sex = Sex,
        a_robot_id = RobotId,
        a_defense = Defense,
        a_sprite_lev = SpriteLev,
        a_sprites = Sprites,
        a_sprite_attr = SpritesAttr,

        b_pos = BPos,
        b_id = Id2,
        b_name = Name2,
        b_lev = Lev2,
        b_power = Power2,
        b_sex = Sex2,
        b_robot_id = RobotId2,
        b_face = Face2,
        b_avatar_id = AvatarId2,
        b_defense = Defense2,
        b_sprite_lev = SpriteLev2,
        b_sprites = Sprites2,
        b_sprite_attr = SpritesAttr2,

        diff_power = abs(Power - Power2),
        step = Step,
        round = Round,

        a_face_update_time = FaceUpdateTime1,
        a_face_file = FaceFile1,
        b_face_update_time = FaceUpdateTime2,
        b_face_file = FaceFile2,
        a_sprites_list = SpritesList,
        b_sprites_list = SpritesList2,
        a_break_groups = BreakGroups,
        b_break_groups = BreakGroups2
    }.

%% 32强、4强 PK信息生成
gen_next_champion_pk(State = #champion_state{step = ?arena_peak_champion_step_256}) ->
    [do_gen_next_champion_pk(Group, State, arena_peak_champion_db:get_ext({champion_256_temp, Group}, []), State) || Group <- lists:seq(1, 16)];
gen_next_champion_pk(State = #champion_state{step = ?arena_peak_champion_step_64}) ->
    [do_gen_next_champion_pk(Group, State, arena_peak_champion_db:get_ext({champion_64_temp, Group}, []), State) || Group <- lists:seq(1, 8)];
gen_next_champion_pk(State) ->
    do_gen_next_champion_pk(0, State, arena_peak_champion_db:get_ext(champion_4_temp, []), State).
do_gen_next_champion_pk(Group, State, L, #champion_state{step = Step, round = Round}) ->
    PosL = step_round_combat_pos(Step, Round),
    [do_gen_next_champion_pk_(Group, State, Pos1, lists:keyfind(Pos1, #peak_champion_32_pk.pos, L), Pos2, lists:keyfind(Pos2, #peak_champion_32_pk.pos, L), L) || {Pos1, Pos2} <- PosL].
do_gen_next_champion_pk_(Group, State, Pos1, #peak_champion_32_pk{id = Id1}, Pos2, #peak_champion_32_pk{id = Id2}, _L) ->
    {ok, R1} = arena_peak_champion_db:get_role(Id1),
    {ok, R2} = arena_peak_champion_db:get_role(Id2),
    d_ets_lib:save_ets(arena_peak_champion_pk, convert_pk(State, 1, Group, Pos1, Pos2, R1, R2)),
    d_ets_lib:save_ets(arena_peak_champion_pk, convert_pk(State, 0, Group, Pos2, Pos1, R2, R1));
do_gen_next_champion_pk_(_Group, _State, _Pos1, _R1, _Pos2, _R2, L) ->
    ?ERR("产生PK信息失败：group:~w ~w:~w pk ~w:~w, list=~w", [_Group, _Pos1, _R1, _Pos2, _R2, L]).

%% 当前回合对战信息
step_round_combat_pos(?arena_peak_champion_step_8, 1) -> [{1,2},{3,4},{5,6},{7,8}];
step_round_combat_pos(?arena_peak_champion_step_8, 2) -> [{9,11},{10,12}];
step_round_combat_pos(?arena_peak_champion_step_8, 3) -> [{13,14}];
step_round_combat_pos(?arena_peak_champion_step_64, 1) -> [{1,2},{3,4},{5,6},{7,8}];
step_round_combat_pos(?arena_peak_champion_step_64, 2) -> [{9,11},{10,12}];
step_round_combat_pos(?arena_peak_champion_step_64, 3) -> [{13,14}];
step_round_combat_pos(?arena_peak_champion_step_256, 1) -> [{1,2},{3,4},{5,6},{7,8},{9,10},{11,12},{13,14},{15,16}];
step_round_combat_pos(?arena_peak_champion_step_256, 2) -> [{17,21},{18,22},{19,23},{20,24}];
step_round_combat_pos(_, _) -> [].

%% 初始化排名
do_init_rank(L) ->
%%    L2 = util:keys_sort([{asc, #arena_peak_champion_role.rank}, #arena_peak_champion_role.score, #arena_peak_champion_role.power], L),
    L2 = util:keys_sort([#arena_peak_champion_role.power, #arena_peak_champion_role.old_score, {asc, #arena_peak_champion_role.old_rank}], L),
    {BasePower, BaseLev} =
        case lists:keysort(#arena_peak_champion_role.power, L) of
            [#arena_peak_champion_role{power = MaxPower, lev = Lev} | _] -> {MaxPower, Lev};
            _ -> {arena_peak_champion_data:get_constant(base_power), arena_peak_champion_data:get_constant(base_lev)}
        end,
    RobotType = arena_peak_champion_data:get_robot_type(BasePower),
    NewL = do_init_rank(L2, 1, [], RobotType, BasePower, BaseLev),
    RankL = [#arena_champion_rank{rank = Rank, old_rank = OldRank, id = Id, score = Score, score_32 = Score32} || #arena_peak_champion_role{id = Id, rank = Rank, old_rank = OldRank, score = Score, score_32 = Score32} <- NewL],
    d_ets_lib:save_d_ets(arena_peak_champion_role, NewL),
    d_ets_lib:save_ets(arena_peak_champion_rank, RankL),
    NewL.

do_init_rank([], Rank, L, _RobotType, _BasePower, _BaseLev) when Rank > 256 -> L;
do_init_rank([], Rank, L, RobotType, BasePower, BaseLev) when Rank =< 256 ->
    R = init_rank_robot(Rank, BasePower, RobotType, BaseLev),
    Group = (Rank - 1) rem ?arena_peak_champion_max_group + 1,
    Score = arena_peak_champion_data:get_score(Rank),
    NewR = R#arena_peak_champion_role{rank = Rank, group = Group, score = Score},
    do_init_rank([], Rank + 1, [NewR | L], RobotType, BasePower, BaseLev);
do_init_rank([R = #arena_peak_champion_role{old_rank = OldRank}| L2], Rank, L, RobotType, BasePower, BaseLev) ->
    Group = (Rank - 1) rem ?arena_peak_champion_max_group + 1,
%%    Score = arena_peak_champion_data:get_score(Rank),
    Score = arena_peak_champion_data:get_score(OldRank),
    NewR = R#arena_peak_champion_role{rank = Rank, group = Group, score = Score},
    do_init_rank(L2, Rank + 1, [NewR | L], RobotType, BasePower, BaseLev).

init_rank_robot(Rank, BasePower, RobotType, BaseLev) ->
    case arena_peak_champion_data:get_robot({RobotType, Rank}) of
        Data = #{robot := _RobotIds, robot_power := _RobotPowers, robot_lev := _RobotLevs} ->
            BaseScore = arena_peak_champion_data:get_score(Rank),
            gen_robot_champion_role(Data, BasePower, BaseLev, Rank, Rank, max(0, BaseScore));
        _ ->
            ?ERR("查找不到机器人数据:rank:~w, id:~w", [Rank, RobotType])
    end.
gen_robot_champion_role(#{robot := RobotIds, robot_power := RobotPowers, robot_lev := RobotLevs}, BasePower, BaseLev, Rank, N, BaseScore) ->
    Score = round(arena_peak_champion_data:get_constant(score_arg) * BaseScore / 1000),
    {MinRatio, MaxRatio} = util:rand_list(RobotPowers),
    PowerRatio = util:rand(MinRatio, MaxRatio),
    Power = round(BasePower * PowerRatio / 1000),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    Sex = util:rand(0, 1),
    Face = util:rand_list(arena_peak_champion_data:get_constant(face_list)),
    [RobotId|_] = AllRobotId = [util:rand_list(RobotIds), util:rand_list(RobotIds), util:rand_list(RobotIds)],
    {MinLev, MaxLev} = util:rand_list(RobotLevs),
    Lev = min(max(10, BaseLev + util:rand(MinLev, MaxLev)), ?max_lev),

    RobotPower = util:ceil(Power/length(AllRobotId)),
    PosInfos = get_formation_info(AllRobotId, 1, [], RobotPower, Lev),

    Group = (Rank - 1) rem ?arena_cluster_champion_max_group + 1,
    #arena_peak_champion_role{
        id = {N, ?arena_cluster_champion_robot_srvid}
        ,name = Name
        ,lev = Lev
        ,sex = Sex
        ,face_id = Face
        ,avatar_bid = 0
        ,sprites = []
        ,sprite_lev = 0
        ,sprites_attr = #attr{}
        ,defense = PosInfos

        ,old_rank = Rank
        ,old_score = Score

        ,robot_id = RobotId

        ,rank = Rank
        ,group = Group
        ,score = Score
        ,power = Power
    }.
get_formation_info([], _Order, L, _RobotPower, _Lev) -> L;
get_formation_info([RobotId | Other], Order, L, Power, Lev) ->
    Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
    Role = Role0#role{lev = Lev},
    #{formation := FormationType, partners := Partners, hallows :={HallowsId, HallowsStep, HallowsSkill}} = robot:get(Role, RobotId, #{power => Power div 5}),
    FormationLev = 1,
    PList = [#arena_peak_role_partner{
        pos = Pos
        ,id = Order * 1000 + Pos
        ,bid = P#partner.bid
        ,lev = P#partner.lev
        ,star = P#partner.star
        ,break_lev = P#partner.break_lev
        ,power = P#partner.power
        ,skin_id = P#partner.use_skin
        ,dower_skill = P#partner.dower_skill
        ,set_skill = P#partner.set_skills
        ,attr = P#partner.all_attr
        ,ext = #{?FIGHT_OBJECT_EXTRA_RESNATE_LEV => P#partner.resonate_lev}
    } || P = #partner{id = Pos} <- Partners],
    {FormationType, FormationLev, PList, 0, []},
    Defense = #arena_peak_role_defense{
        order = Order
        ,formation_type = FormationType
        ,hallows_id = HallowsId
        ,hallows_lev = HallowsStep
        ,hallows_skill_lev = HallowsSkill
        ,hallows_look_id = 0
        ,power = lists:sum([PowerT || #arena_peak_role_partner{power = PowerT} <- PList])
        ,plist = PList
    },
    get_formation_info(Other, Order + 1, [ Defense | L], Power, Lev).
