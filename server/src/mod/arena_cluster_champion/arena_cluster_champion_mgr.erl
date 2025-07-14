%%---------------------------------------------------
%% 竞技冠军赛管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(arena_cluster_champion_mgr).
-behaviour(gen_fsm).
-export(
   [
    m/0
    ,info/1
    ,cast/1
    ,call/1
    ,apply/1
    ,start_link/0
   ]
  ).
-export([
    sync_role/2
    ,extract_join_role/0
    ,async_fun_combat_over/5
    ,do_update_pk_info/1
    ,notice_msg/2
    ,calc_bet_ratio/2
    ,zero_update/0
    ,apply_pre_load_combat_fighter/1
    ,update_combat_fighter/1
]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2]).
-export([score_notice/2, score_ready/2, score_ready2/2, score_guess/2, score_fight/2]).
-export([champion_ready/2, champion_ready2/2, champion_guess/2, champion_fight/2, champion_end/2]).
-export([cluster_cast/3]).
-export([cluster_call/3]).
-export([gm_open/0, gm_set_srv_id/0, gm_set_open/0]).
-export([gm_get_all_robot_star/0]).

-include("common.hrl").
-include("role.hrl").
-include("arena_champion.hrl").
-include("arena.hrl").
-include("formation.hrl").
-include("partner.hrl").
-include("combat.hrl").
-include("guild.hrl").
-include("looks.hrl").
-include("avatar.hrl").
-include("log.hrl").
-include("mail.hrl").
-include("game_assets.hrl").
-include("partner.hrl").
-include("var.hrl").
-include("activity.hrl").
-include("getui.hrl").
-include("replay_hall.hrl").
-include("trigger.hrl").
-include("sky_ladder.hrl").
-include("sprite.hrl").
-include("cluster_dynamic_group.hrl").

gm_get_all_robot_star() ->
    L = ets:tab2list(arena_cluster_champion_formation_info),
    L2 = lists:flatten([[Star || #{star := Star} <- PList]  || {RoleId, FormationType, FormationLev, PList, SpriteLev, Sprites} <- L]),
    Fun = fun(Star, Acc) ->
        case Star =< 5 of
            true ->
                OldStar = list_util:keyfind(Star, Acc, 0),
                lists:keystore(Star, 1, Acc, {Star, OldStar+1});
            _ -> Acc
        end
          end,
    lists:foldl(Fun, [], L2).

%% @doc gm命令
gm_open() ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            m();
        _ ->
            skip
    end.
gm_set_srv_id() ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            Sid = sys_lib:srv_id(),
            sys_env:save(arena_cluster_champion_srv_id, Sid),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, save, [arena_cluster_champion_srv_id, Sid]);
        _ ->
            skip
    end.
gm_set_open() ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            info(gm_init_season);
        _ ->
            skip
    end.

%% @doc 跨服cast
cluster_cast(M, F, A) ->
    Sid = sys_env:get(arena_cluster_champion_srv_id, cluster_dynamic_group:group_main_srvid(?cluster_group_type_normal)),
    Flag = get_merge_status(),
    case Sid of
        _ when Flag -> apply(M, F, A);
        undefined -> apply(M, F, A);
        _ -> cluster_lib:cast(Sid, M, F, A)
    end.

%% @doc 跨服call
cluster_call(M, F, A) ->
    Sid = sys_env:get(arena_cluster_champion_srv_id, cluster_dynamic_group:group_main_srvid(?cluster_group_type_normal)),
    Flag = get_merge_status(),
    case Sid of
        _ when Flag -> apply(M, F, A);
        undefined -> apply(M, F, A);
        _ -> cluster_lib:call(Sid, M, F, A)
    end.

%% @doc 判断天梯人数是否符合要求
check_sky_roles() ->
    RoleNum = sky_ladder_lib:get_role_rank_num(),
    ?INFO("周冠军赛天梯人数判断:~w", [RoleNum]),
    RoleNum >= arena_cluster_champion_data:get_const(open_number_limit).

%% @doc 计算下注赠率
-spec calc_bet_ratio(non_neg_integer(), non_neg_integer()) -> non_neg_integer().
calc_bet_ratio(Val, Val) -> 1750;
calc_bet_ratio(Val1, Val2) when Val1 > Val2 -> %% 热门
    round((2 - Val1 / (Val1 + Val2) * 0.5) * 1000);
calc_bet_ratio(Val1, Val2) -> %% 冷门
    round((1.5 + Val2 / (Val1 + Val2) * 0.5) * 1000).

%% @doc 同步信息角色
-spec sync_role(#role{}, atom()) -> ok.
sync_role(Role = #role{id = RoleId}, Flag) ->
    case cluster_call(ets, member, [arena_cluster_champion_role, RoleId]) of
        true ->
            sync_role_(Role, Flag);
        _ -> skip
    end,
%%    case ets:member(arena_cluster_champion_role, RoleId) of
%%        true -> sync_role_(Role, Flag);
%%        _ -> skip
%%    end,
    ok.
sync_role_(Role = #role{id = RoleId, max_power = MaxPower, arena_max_power = ArenaMaxPower}, power) ->
    Power = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    L = [{#arena_champion_role.power, Power}, {#arena_champion_role.max_power, lists:max([Power, MaxPower, ArenaMaxPower])}, {#arena_champion_role.time, date:unixtime()}],
    cluster_cast(ets, update_element, [arena_cluster_champion_role, RoleId, L]);
%%    ets:update_element(arena_cluster_champion_role, RoleId, L);
sync_role_(Role = #role{id = RoleId, lev = Lev, name = Name, face_id = FaceId, guild_bag = #guild_bag{id = Gid, name = GName}, m_look = #m_look{use_id = LookId}, m_avatar = #m_avatar{used = AvatarId}, max_power = MaxPower, arena_max_power = ArenaMaxPower}, _Flag) ->
    Power = formation:get_sys_formation_power(Role, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Role),
    L = [{#arena_champion_role.lev, Lev}, {#arena_champion_role.name, Name}, {#arena_champion_role.power, Power}, {#arena_champion_role.face, FaceId}, {#arena_champion_role.gid, Gid}, {#arena_champion_role.gname, GName}, {#arena_champion_role.lookid, LookId}, {#arena_champion_role.avatar_id, AvatarId}, {#arena_champion_role.max_power, max(Power, max(MaxPower, ArenaMaxPower))}, {#arena_champion_role.time, date:unixtime()}, {#arena_champion_role.face_update_time, FaceUpdateTime}, {#arena_champion_role.face_file, FaceFile}],
    cluster_cast(ets, update_element, [arena_cluster_champion_role, RoleId, L]).
%%    ets:update_element(arena_cluster_champion_role, RoleId, L).

%% @doc 抽取参与角色信息
-spec extract_join_role() -> ok.
extract_join_role() ->
    [combat_replay_mgr:dec_replay_reference(ReplayId) || {ReplayId} <- ets:tab2list(arena_cluster_champion_replay)],
    d_ets_lib:clear_d_ets(arena_cluster_champion_replay),
    d_ets_lib:clear_d_ets(arena_cluster_champion_role),
    d_ets_lib:clear_d_ets(arena_cluster_champion_bet),
    d_ets_lib:clear_d_ets(arena_cluster_champion_pk),
    ets:delete_all_objects(arena_cluster_champion_rank),
    do_extract_join_role(1),
    info({notify_score_start}).
do_extract_join_role(Rank) when Rank =< ?arena_cluster_champion_max_num ->
    case sky_ladder_lib:rank_role(Rank) of
        {ok, SkyRole = #sky_ladder_role{id = Id, face = Face, name = Name, lev = Lev, robot_unit = RobotId}} when RobotId > 0 ->
            put(arena_cluster_sky_robot, [{Rank, Name, Lev, Face} | util:get(arena_cluster_sky_robot, [])]),
            do_extract_join_role(Rank + 1);
        {ok, SkyRole = #sky_ladder_role{id = Id}} ->
            Score = arena_cluster_champion_data:get_score(Rank),
            ChampionRole = to_champion_role(SkyRole, Rank),
            d_ets_lib:save_ets(arena_cluster_champion_role, ChampionRole),
            ets:insert(arena_cluster_champion_rank, #arena_champion_rank{rank = Rank, old_rank = Rank, id = Id, score = Score}),
            role_lib:cast(by_id, Id, {?MODULE, sync_role, [all]}),
            do_extract_join_role(Rank + 1);
        _ ->
            ok
    end;
do_extract_join_role(_Rank) ->
    ?INFO("参与人数:~w", [ets:info(arena_cluster_champion_role, size)]),
    case erase(arena_cluster_sky_robot) of
        L = [_|_] ->
            List = ets:tab2list(arena_cluster_champion_role),
            BasePower =
                case lists:keysort(#arena_champion_role.max_power, List) of
                    [#arena_champion_role{max_power = MaxPower} | _] -> MaxPower;
                    _ -> ?arena_cluster_champion_base_power
                end,
            ?INFO("补充机器人参与人数:~w", [length(L)]),
            RobotType = arena_cluster_champion_data:get_robot_type(BasePower),
            [init_rank_robot(Rank, BasePower, Lev, Name, Face, RobotType) || {Rank, Name, Lev, Face} <- L],
            ok;
        _ -> ok
    end.
init_rank_robot(Rank, BasePower, BaseLev, Name, Face, RobotType) ->
    case arena_cluster_champion_data:get_robot({RobotType, Rank}) of
        Data = #{robot := _RobotIds, robot_power := _RobotPowers, robot_lev := _RobotLevs, score := Score} ->
            BaseScore = arena_cluster_champion_data:get_score(Rank),
            R1 = gen_robot_champion_role(Data, BasePower, BaseLev, Rank, Rank, max(0, BaseScore)),
            R = R1#arena_champion_role{name = Name, face = Face, lev = BaseLev},
            d_ets_lib:save_ets(arena_cluster_champion_role, R),
            ets:insert(arena_cluster_champion_rank, #arena_champion_rank{rank = Rank, old_rank = Rank, score = R#arena_champion_role.score, id = {Rank, ?arena_cluster_champion_robot_srvid}}),
            ok;
        _ ->
            ?ERR("查找不到机器人数据:rank:~w, id:~w", [Rank, Rank])
    end.
to_champion_role(#sky_ladder_role{id = Id, name = Name, robot_unit = RobotId, lev = Lev, sex = Sex, gid = Gid, gname = Gname, face = Face, power = Power, lookid = LookId, avatar_id = AvatarId, face_update_time = FaceUpdateTime, face_file = FaceFile}, Rank) ->
    Group = (Rank - 1) rem ?arena_cluster_champion_max_group + 1,
    Score = arena_cluster_champion_data:get_score(Rank),
    MaxPower = case role_robot:get_role(Id) of
        {ok, #role_robot{max_power = MaxPowerT}} -> MaxPowerT;
        _ -> ?arena_cluster_champion_base_power
    end,
    #arena_champion_role{id = Id, robot_id = RobotId, name = Name, lev = Lev, sex = Sex, gid = Gid, gname = Gname, face = Face, power = Power, max_power = MaxPower, lookid = LookId, old_score = Score, old_rank = Rank, rank = Rank, avatar_id = AvatarId, group = Group, score = Score, face_update_time = FaceUpdateTime, face_file = FaceFile}.

%% @doc 0点更新处理
-spec zero_update() -> ok.
zero_update() ->
    info(zero_update).

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    case ets:info(arena_cluster_champion_role, size) of
        0 -> extract_join_role();
        _ ->
            gen_fsm:send_event(?MODULE, timeout) 
    end.

%% @doc INFO信息请求
info(Info) ->
    ?MODULE ! Info.

%% @doc cast异步请求
cast(Event) ->
    gen_fsm:send_all_state_event(?MODULE, Event).

%% @doc call同步请求
call(Event) ->
    ?GFCALL(?MODULE, Event).

%% @doc 异步调用方法
apply({M, F, A}) ->
    cluster_cast(arena_cluster_champion_mgr, info, [{apply, M, F, A}]).
%%    info({apply, M, F, A}).

start_link()->
    gen_fsm:start_link({local, ?MODULE}, ?MODULE, [], []).

init([])->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),
    %% 录像引用记录 方便后面清理数据
    d_ets_lib:new_d_ets(arena_cluster_champion_replay, "dets/arena_cluster_champion_replay.dets", 1, set),
    d_ets_lib:load_dets_to_ets(arena_cluster_champion_replay, undefined),
    %% 个人押注信息
    d_ets_lib:new_d_ets(arena_cluster_champion_bet, "dets/arena_cluster_champion_bet.dets", #champion_bet.id, set),
    d_ets_lib:load_dets_to_ets(arena_cluster_champion_bet, undefined),
    %% 额外信息
    d_ets_lib:new_d_ets(arena_cluster_champion_ext, "dets/arena_cluster_champion_ext.dets", 1, set),
    d_ets_lib:load_dets_to_ets(arena_cluster_champion_ext, undefined),
    %% 结果信息
    d_ets_lib:new_d_ets(arena_cluster_champion_result, "dets/arena_cluster_champion_result.dets", #champion_result.id, set),
    d_ets_lib:load_dets_to_ets(arena_cluster_champion_result, undefined),
    %% PK 战斗信息
    d_ets_lib:new_d_ets(arena_cluster_champion_pk, "dets/arena_cluster_champion_pk.dets", #champion_pk.id, set),
%%    d_ets_lib:load_dets_to_ets(arena_cluster_champion_pk, undefined),
    arena_champion_ver:do_init_champion_pk(arena_cluster_champion_pk),
    %% 角色PK 战斗日志信息
    d_ets_lib:new_d_ets(arena_cluster_champion_role_log, "dets/arena_cluster_champion_role_log.dets", #champion_role_log.id, set),
    d_ets_lib:load_dets_to_ets(arena_cluster_champion_role_log, undefined),
    %% 参战角色信息
    d_ets_lib:new_d_ets(arena_cluster_champion_role, "dets/arena_cluster_champion_role.dets", #arena_champion_role.id, set),
    d_ets_lib:load_dets_to_ets(arena_cluster_champion_role, fun(D) -> arena_champion_mgr:arena_champion_role_ver(D) end),
    %% 实时排行榜
    d_ets_lib:new_ets(arena_cluster_champion_rank, #arena_champion_rank.rank, set),
    ets:foldl(fun(#arena_champion_role{id = Id, rank = Rank, old_rank = OldRank, score = Score, score_32 = Score32}, _) ->
                ets:insert(arena_cluster_champion_rank, #arena_champion_rank{rank = Rank, old_rank = OldRank, id = Id, score = Score, score_32 = Score32})
              end, 0, arena_cluster_champion_role),

    d_ets_lib:new_ets(arena_cluster_champion_formation, 1, set),
    d_ets_lib:new_ets(arena_cluster_champion_formation_info, 1, set),
    sys_env:set(arena_cluster_champion_set_formation, ?true),   %% 当前阵法设置开闭（?true时才能更新)
    Ms = date:unixtime(ms),
    erlang:send_after(20000, self(), init_next_season_time),
    util:set_timer(notice_msg, ?minu_s(10), {notice_msg, 1}),
    init_merge(),
    {StateName, State} = init_state(Ms),
    ?INFO("启动完成:~w", [StateName]),
    {ok, StateName, State, max(1, State#champion_state.state_end_time - Ms)}.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

%% GM重置赛季
handle_info(gm_init_season, StateName, State) ->
%%    self() ! init_next_season_time,
    Now = date:unixtime(),
    SeasonStartTime = date:unixtime({zero, Now + 10}),
    SeasonEndTime = SeasonStartTime + ?day_s(7) - ?minu_s(5),
    zero_update(),
    continue(StateName, State#champion_state{season_start_time = SeasonStartTime, season_end_time = SeasonEndTime});

handle_info({gm_set_state, NewState}, StateName, _State) ->
    continue(StateName, NewState);

%% 主服同步神器幻化信息到每个满足领取条件角色的服
handle_info({sync_local_hallows_look, RoleId, Rank, EndTime}, StateName, State) ->
    Now = date:unixtime(),
    List0 = sys_env:get(arena_cluster_champion_hallows_look, []),
    List1 = [T ||T =  {_, _, EndTime0} <- List0, EndTime0 > Now],   %% 新数据则保留，老数据则清除
    List = lists:keystore(RoleId, 1, List1, {RoleId, Rank, EndTime}),
    sys_env:save(arena_cluster_champion_hallows_look, List),
    ?INFO("跨服冠军赛神器幻化数据变化前 ~w 变化后 ~w", [List0, List]),
    role_lib:cast(by_id, RoleId, {hallows_look, arena_cluster_champion_activate, []}),
    continue(StateName, State);

%% 设置下一期时间
handle_info(init_next_season_time, StateName, State = #champion_state{season_start_time = SeasonStartTime0, season_end_time = SeasonEndTime0}) ->
    Now = date:unixtime(),
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            case SeasonStartTime0 =:= 0 orelse SeasonStartTime0 > Now orelse Now > SeasonEndTime0 of
                true ->
                    SeasonStartTime = Now + date:week_next_diff([7], {0, 0, 0}),
                    SeasonEndTime = SeasonStartTime + ?day_s(7) - ?minu_s(5),
                    StepStatusTime = SeasonStartTime + date:time_sec(?arena_cluster_champion_time_score_start),
                    util:set_timer(notice_msg, ?minu_s(40), {notice_msg, 1}),
                    ?INFO("初始化下一赛期时间,now=~w start_time=~w, end_time=~w", [Now, SeasonStartTime, SeasonEndTime]),
                    continue(StateName, State#champion_state{season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, step_status_time = StepStatusTime});
                _ ->
                    continue(StateName, State)
            end;
        _ ->
            continue(StateName, State)
    end;

%% @doc 通知选拔赛开始(本次赛季开始)
handle_info({notify_score_start}, StateName, State) ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            case ets:info(arena_cluster_champion_role, size) of
                N when N > 0 ->
                    ?INFO("玩家存在参与资格人数:~w  ~w", [N, StateName]),
                    RL = case ets:match_object(arena_cluster_champion_role, #arena_champion_role{old_rank = N, _='_'}) of
                             RL1 = [_ | _] -> RL1;
                             _ ->
                                 ?ERR("数据异常，查找不到指定名次数据", []),
                                 ets:tab2list(arena_cluster_champion_role)
                         end,
                    [#arena_champion_role{id = RoleId, max_power = Power, lev = Lev, old_score = OldScore} | _] = RL,
                    d_ets_lib:save_ets(arena_cluster_champion_ext, {last_role, RoleId}),
                    put(pk_list, lists:concat(ets:match(arena_cluster_champion_role, #arena_champion_role{id = '$1', robot_id = 0, _ = '_'}))),
                    self() ! load_pk_info,
                    init_robot(N + 1, 1, Power, Lev, OldScore);
                N ->
                    ?ERR("没有玩家存在参与资格:~w ~w", [N, StateName]),
                    d_ets_lib:save_ets(arena_cluster_champion_ext, {last_role, null}),
                    init_robot(1, 1, ?arena_cluster_champion_base_power, ?arena_cluster_champion_base_lev, ?arena_cluster_champion_base_score)
            end,
            Now = date:unixtime(),
            SeasonStartTime = date:unixtime({zero, Now + 10}),
%%            SeasonEndTime = SeasonStartTime + ?day_s(1) + date:time_sec(?arena_cluster_champion_time_champion_end),
            SeasonEndTime = SeasonStartTime + ?day_s(7) - ?minu_s(5),
            NewState = State#champion_state{step = ?arena_cluster_champion_step_score, step_status = 0, season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, round = 0, round_status = 0},
            save_state(score_notice, NewState),
            util:set_timer(notice_msg, ?minu_s(2), {notice_msg, 1}),
            self() ! {notify_state, 1},
            Sid = sys_lib:srv_id(),
            sys_env:save(arena_cluster_champion_srv_id, Sid),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, save, [arena_cluster_champion_srv_id, Sid]),
            erase(arena_cluster_champion_is_open),
%%            getui:batch_send_msg(?getui_type_batch_champion, ?T("冠军赛提醒"), util:fbin(?T("冒险者大人，您在~ts的「冠军赛」即将开始啦，参与可获竞技声望、稀有称号等丰厚奖励哦"), [sys_env:get(zone_name)])),
            continue(score_notice, NewState);
        _ ->
            continue(StateName, State)
    end;

%% 0点更新处理
handle_info(zero_update, StateName, State = #champion_state{season_start_time = SeasonStartTime, season_end_time = SeasonEndTime}) ->
    Now = date:unixtime(),
    ?INFO("周冠军赛0点检查:~w now=~w season_start_time=~w season_end_time=~w", [StateName, Now, SeasonStartTime, SeasonEndTime]),
    %% 这里只会将主服的状态设置，非主服的不会处理，在周日晚上12点的时候会重置主服，并且重新设置赛季时间, 只在周日早上0点才会开启活动
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            Week = date:day_of_the_week(Now + ?minu_s(10)),
            case Now >= SeasonStartTime andalso Now < SeasonEndTime andalso StateName =:= idle of
                true when Week == 7 ->
                    case check_sky_roles() of
                        true ->
                            Timeout = date:next_diff(?arena_cluster_champion_time_score_start),
                            EndTime = Now + Timeout,
                            mail_notify_start(Now + Timeout),
                            ?INFO("周冠军赛今天开始,距离开启时间:~w", [Timeout]),
                            activity_global:set_and_push(?activity_arena_cluster_champion, 1, [EndTime]),
                            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, activity_global, set_and_push, [?activity_arena_cluster_champion, 1, [EndTime]]),
                            NewState = set_state_timeout(State#champion_state{step = ?arena_cluster_champion_step_score, step_status = 0, step_status_time = Now + Timeout, round = 0, round_status = 0}, Timeout * 1000),
                            util:set_timer(notice_msg, ?minu_s(2), {notice_msg, 1}),
                            erase(arena_cluster_champion_is_open),
                            Sid = sys_lib:srv_id(),
                            sys_env:save(arena_cluster_champion_srv_id, Sid),
                            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, save, [arena_cluster_champion_srv_id, Sid]),
                            continue(score_notice, NewState);
                        _ ->
                            ?INFO("周冠军赛赛季参与人数不足, 不开启", []),
                            self() ! init_next_season_time,
                            put(arena_cluster_champion_is_open, 2),
                            Sid = sys_lib:srv_id(),
                            sys_env:save(arena_cluster_champion_srv_id, Sid),
                            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, save, [arena_cluster_champion_srv_id, Sid]),
                            continue(StateName, State#champion_state{season_start_time = 0})
                    end;
                _ when Now > SeasonEndTime andalso StateName =:= idle -> %% 赛季结束了 重新初始化 主服从周日晚上0点开始 每天都会判断这里来修正状态
                    ?INFO("周冠军赛赛季已结束,结束时间:~w", [SeasonEndTime]),
                    self() ! init_next_season_time,
                    continue(StateName, State);
                _ ->
                    continue(StateName, State)
            end;
        _ ->
            continue(StateName, State)
    end;

%% @doc 公告处理
%%handle_info({notice_msg, N}, StateName = idle, State = #champion_state{step_status_time = StepTime}) ->
%%    case is_open() andalso sky_ladder_mgr:check_open() of
%%        true ->
%%            case date:day_diff(StepTime, date:unixtime()) of
%%                1 ->
%%                    notice_msg(StateName, #{}),
%%                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [StateName, #{}]),
%%                    util:set_timer(notice_msg, ?minu_s(40), {notice_msg, N + 1});
%%                _ ->
%%                    util:set_timer(notice_msg, ?minu_s(60), {notice_msg, N + 1})
%%            end,
%%            continue(StateName, State);
%%        _ ->
%%            continue(StateName, State)
%%    end;
handle_info({notice_msg, N}, StateName = score_notice, State) ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            notice_msg(StateName, #{num => 2}),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [StateName, #{num => 2}]),
            util:set_timer(notice_msg, ?minu_s(15), {notice_msg, N + 1}),
%%            {Hour, _Minu, _Sec} = time(),
%%            case Hour >= 20 of
%%                true ->
%%                    notice_msg(StateName, #{num => 2}),
%%                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [StateName, #{num => 2}]),
%%                    util:set_timer(notice_msg, ?minu_s(5), {notice_msg, N + 1});
%%                _ ->
%%                    notice_msg(StateName, #{num => N rem 2}),
%%                    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [StateName, #{num => N rem 2}]),
%%                    util:set_timer(notice_msg, ?minu_s(20), {notice_msg, N + 1})
%%            end,
            continue(StateName, State);
        _ ->
            continue(StateName, State)
    end;

%% 机器人增加积分
handle_info({add_score, _Id, 0}, StateName = score_fight, State) ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            dec_combat_num();
        _ -> skip
    end,
    continue(StateName, State);
handle_info({add_score, Id, AddScore}, StateName = score_fight, State) ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            dec_combat_num(),
            case arena_cluster_champion_lib:get_role(Id) of
                {ok, R = #arena_champion_role{score = Score}} ->
                    update_rank(R#arena_champion_role{score = Score + AddScore});
                _ ->
                    ?ERR("获取竞技冠军参战者信息失败:~w, ~w", [Id, AddScore])
            end,
            continue(StateName, State);
        _ ->
            continue(StateName, State)
    end;

%% 加载PK信息 (考虑角色信息太多，分步加载）
handle_info(load_pk_info, StateName, State) when StateName =:= score_ready orelse StateName =:= champion_ready orelse StateName =:= score_notice ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            case get(pk_list) of
                [RoleId | T] when StateName =:= score_notice -> %% 先把不存在的角色从数据库加载进来，以便等下调用
                    erlang:send_after(100, self(), load_pk_info),
                    pre_load_role(RoleId),
                    put(pk_list, T);
                [RoleId | T] ->
                    put(pk_list, T),
                    erlang:send_after(10, self(), load_pk_info),
                    {ok, PK} = arena_cluster_champion_lib:get_pk(RoleId),
                    do_update_pk_info(PK);
                _ -> ?DEBUG("加载角色阵法信息完成", [])
            end,
            continue(StateName, State);
        _ ->
            continue(StateName, State)
    end;

%% 战斗结束状态通知
handle_info({combat_end_notify, Flag}, StateName, State) ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            sys_env:set(arena_cluster_champion_set_formation, ?true),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, set, [arena_cluster_champion_set_formation, ?true]),
            ?INFO("所有战斗计算结束，通知前端刷新UI进入录像观战:~w", [Flag]),
            self() ! {notify_state, 2},
            continue(StateName, State);
        _ ->
            continue(StateName, State)
    end;

%% 广播状态信息
handle_info({notify_state, Flag}, StateName, State) ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            ?DEBUG("通知全服状态发生变化:~w", [Flag]),
            Data = pack_state(Flag, State),
            role_group:send(world, proto_lib:pack(26200, Data)),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, role_group, send, [world, proto_lib:pack(26200, Data)]),
            continue(StateName, State);
        _ ->
            continue(StateName, State)
    end;

%% 角色获取状态信息
handle_info({push_state, ConnPid}, StateName, State) ->
    case is_open() andalso sky_ladder_mgr:check_open() of
        true ->
            sys_conn:pack_send(ConnPid, 26200, pack_state(0, State)),
            continue(StateName, State);
        _ ->
            sys_conn:pack_send(ConnPid, 26200, pack_state(0, State)),
            continue(StateName, State)
    end;

%% gm状态切换
handle_info(cluster_change, StateName, State) ->
    ?INFO("转换为跨服模式"),
    d_ets_lib:save_d_ets(arena_cluster_champion_ext, {arena_champion_merge_status, false}),
    continue(StateName, State);

%% 方法调用 
handle_info({apply, M, F, A}, StateName, State) ->
%%    case is_open() andalso sky_ladder_mgr:check_open() of
    case sky_ladder_mgr:check_open() of
        true ->
            try
                util:exec_fun(M, F, [StateName, State | A])
            catch
                X:E -> ?ERR("~w 执行方法:~w:~w, ~w, 出错:~w:~w ~w, state:~w", [StateName, M, F, A, X, E, erlang:get_stacktrace(), State])
            end,
            continue(StateName, State);
        _ ->
            continue(StateName, State)
    end;

%% gm状态切换
handle_info({gm_set_state, NewStateName, NewState}, StateName, State) ->
    ?INFO("gm设置状态信息:~w, ~w ==> ~w, ~w", [StateName, State, NewStateName, NewState]),
    continue(NewStateName, NewState);

%% gm状态切换
handle_info({cluster_dynamic_sys_state, NewStateName, NewState}, StateName, State) ->
    ?INFO("同步了小跨服中心服数据状态信息:~w, ~w ==> ~w, ~w", [StateName, State, NewStateName, NewState]),
    continue(NewStateName, NewState);

handle_info(_Info, StateName, State) ->
    ?INFO("接收到信息:~w, ~w", [StateName, _Info]),
    continue(StateName, State).

terminate(_Reason, StateName, State) ->
    ?INFO("开始关闭"),
    save_state(StateName, State),
    sys_env:save(arena_cluster_champion_srv_id),
    dets:insert(arena_cluster_champion_role, ets:tab2list(arena_cluster_champion_role)),
    dets:insert(arena_cluster_champion_ext, ets:tab2list(arena_cluster_champion_ext)),
    dets:insert(arena_cluster_champion_replay, ets:tab2list(arena_cluster_champion_replay)),
    dets:insert(arena_cluster_champion_bet, ets:tab2list(arena_cluster_champion_bet)),
    dets:insert(arena_cluster_champion_pk, ets:tab2list(arena_cluster_champion_pk)),
    dets:insert(arena_cluster_champion_role_log, ets:tab2list(arena_cluster_champion_role_log)),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 设置设置超时时间
set_state_timeout(State, Timeout) ->
    Ms = date:unixtime(ms),
    State#champion_state{state_start_time = Ms, state_end_time = Ms + Timeout}.

%% 继续下一个状态
continue(StateName, State = #champion_state{state_end_time = EndTime}) ->
    {next_state, StateName, State, max(1, EndTime - date:unixtime(ms))}.

continue(StateName, Reply, State = #champion_state{state_end_time = EndTime}) ->
    {reply, Reply, StateName, State, max(1, EndTime - date:unixtime(ms))}.

%% 初始化状态
init_state(Ms) ->
    StateInfo = arena_cluster_champion_lib:get_ext(arena_champion_state, #{}),
    State = #champion_state{
               season_start_time = maps:get(season_start_time, StateInfo, 0)
               ,season_end_time = maps:get(season_end_time, StateInfo, 0)
               ,state_start_time = maps:get(state_start_time, StateInfo, Ms)
               ,state_end_time = maps:get(state_end_time, StateInfo, Ms + 864000000)
               ,step = maps:get(step, StateInfo, 0)
               ,step_status = maps:get(step_status, StateInfo, 0)
               ,step_status_time = maps:get(step_status_time, StateInfo, 0)
               ,round = maps:get(round, StateInfo, 0)
               ,round_status = maps:get(round_status, StateInfo, 0)
              },
    StateName = maps:get(state_name, StateInfo, idle),
    case StateName of 
        score_notice ->
            activity_global:set_and_push(?activity_arena_cluster_champion, 1, [State#champion_state.step_status_time]),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, activity_global, set_and_push, [?activity_arena_cluster_champion, 1, [State#champion_state.step_status_time]]);
        _ -> pass 
    end,
    {StateName, State}.

%% 状态保存
save_state(StateName, #champion_state{state_start_time = StateStartTime, state_end_time = StateEndTime, season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, step = Step, step_status = StepStatus, step_status_time = StepStatusTime, round = Round, round_status = RoundStatus}) ->
    d_ets_lib:save_d_ets(arena_cluster_champion_ext, {arena_champion_state, #{season_start_time => SeasonStartTime, season_end_time => SeasonEndTime, state_name => StateName, state_start_time => StateStartTime, state_end_time => StateEndTime, step => Step, step_status => StepStatus, step_status_time => StepStatusTime, round => Round, round_status => RoundStatus}}).

%% 打包状态信息
pack_state(Flag, #champion_state{step = Step, step_status = StepStatus, step_status_time = StepStatusTime, round = Round, round_status = RoundStatus, season_start_time = SeasonStartTime, season_end_time = SeasonEndTime, state_end_time = StateEndTime}) ->
    case get(arena_cluster_champion_is_open) of
        2 -> {0, 0, 0, 0, 0, 0, 0, 0, 0, <<>>, 2};
        _ ->
            RoundStatusTime = date:unixtime() + (StateEndTime - date:unixtime(ms)) div 1000,
            Sid = sys_env:get(arena_cluster_champion_srv_id, sys_lib:srv_id()),
            {SeasonStartTime, SeasonEndTime, Step, StepStatus, StepStatusTime, Round, RoundStatus, RoundStatusTime, Flag, Sid, 0}
    end.

%% 各个阶段时间 
step_time(?arena_cluster_champion_step_score) ->
    (?arena_cluster_champion_time_score_ready + ?arena_cluster_champion_time_score_guess + ?arena_cluster_champion_time_score_fight) * ?arena_cluster_champion_max_round_score;
step_time(?arena_cluster_champion_step_64) ->
    (?arena_cluster_champion_time_champion_ready + ?arena_cluster_champion_time_champion_guess + ?arena_cluster_champion_time_champion_fight) * ?arena_cluster_champion_max_round_64
    + (?arena_cluster_champion_time_champion_ready + ?arena_cluster_champion_time_champion_guess + ?arena_cluster_champion_time_champion_fight) * ?arena_cluster_champion_max_round_8;
step_time(?arena_cluster_champion_step_8) ->
    (?arena_cluster_champion_time_champion_ready + ?arena_cluster_champion_time_champion_guess + ?arena_cluster_champion_time_champion_fight) * ?arena_cluster_champion_max_round_8;
step_time(all) ->
    (?arena_cluster_champion_time_score_ready + ?arena_cluster_champion_time_score_guess + ?arena_cluster_champion_time_score_fight) * ?arena_cluster_champion_max_round_score
        + (?arena_cluster_champion_time_champion_ready + ?arena_cluster_champion_time_champion_guess + ?arena_cluster_champion_time_champion_fight) * ?arena_cluster_champion_max_round_64
        + (?arena_cluster_champion_time_champion_ready + ?arena_cluster_champion_time_champion_guess + ?arena_cluster_champion_time_champion_fight) * ?arena_cluster_champion_max_round_8;
%%step_time(all) ->
%%    step_time(?arena_cluster_champion_step_score) + step_time(?arena_cluster_champion_step_64) + step_time(?arena_cluster_champion_step_8);
step_time(_) ->
    (?arena_cluster_champion_time_score_ready + ?arena_cluster_champion_time_score_guess + ?arena_cluster_champion_time_score_fight) * ?arena_cluster_champion_max_round_score
     + (?arena_cluster_champion_time_champion_ready + ?arena_cluster_champion_time_champion_guess + ?arena_cluster_champion_time_champion_fight) * ?arena_cluster_champion_max_round_64
    + (?arena_cluster_champion_time_champion_ready + ?arena_cluster_champion_time_champion_guess + ?arena_cluster_champion_time_champion_fight) * ?arena_cluster_champion_max_round_8.


%% 空闲
idle(timeout, State) ->
    ?INFO("空闲时间超时"),
    continue(idle, set_state_timeout(State, 86400000));
idle(_Any, State) ->
    continue(idle, State).

%% 选拔赛 公告阶段
score_notice(timeout, State) ->
    case ets:info(arena_cluster_champion_role, size) of
        0 ->
            ?ERR("竞技场参与人数为0，采集数据"),
            extract_join_role(),
            continue(score_notice, set_state_timeout(State, 100));
        _ ->
            ?INFO("选拔赛进入准备阶段:1"),
            d_ets_lib:clear_d_ets(arena_cluster_champion_ext, top_three),
            notice_msg(score_start, #{}),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [score_start, #{}]),
            Now = date:unixtime(),
            StepStatusTime = Now + step_time(all),
            NewState = State#champion_state{round = 1, round_status = ?arena_champion_round_status_ready, step_status = 1, step_status_time = StepStatusTime},
            activity_global:set_and_push(?activity_arena_cluster_champion, 2, [StepStatusTime]),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, activity_global, set_and_push, [?activity_arena_cluster_champion, 2, [StepStatusTime]]),
            score_match(NewState),
            ets:delete_all_objects(arena_cluster_champion_formation),
            ets:delete_all_objects(arena_cluster_champion_formation_info),
            ?INFO("选拔赛匹配对手完成:1", []),
            Timeout = ?arena_cluster_champion_time_score_ready,
            self() ! {notify_state, 1},
            continue(score_ready, set_state_timeout(NewState, Timeout * 1000)) 
    end;
score_notice(_Any, State) ->
    continue(score_notice, State).

%% 选拔赛 准备
score_ready(timeout, State = #champion_state{}) ->
    ?INFO("选拔赛进入准备结束期:~w", [State#champion_state.round]),
    sys_env:set(arena_cluster_champion_set_formation, ?false),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, set, [arena_cluster_champion_set_formation, ?false]),
    Timeout = 2,
    continue(score_ready2, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_guess}, Timeout * 1000));
score_ready(_Any, State) ->
    continue(score_ready, State).

%% 选拔赛 准备
score_ready2(timeout, State = #champion_state{round = Round}) ->
    ?INFO("选拔赛进入竞猜阶段:~w", [State#champion_state.round]),
    sys_env:set(arena_cluster_champion_set_formation, ?false),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, set, [arena_cluster_champion_set_formation, ?false]),
    score_pre_load_combat_fighter(Round),
    guess_score_supply(arena_cluster_champion_data:get_const(guess_number1), State),
    select_guess(State),
    Timeout = ?arena_cluster_champion_time_score_guess,
    self() ! {notify_state, 1},
    continue(score_guess, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_guess}, Timeout * 1000));
score_ready2(_Any, State) ->
    continue(score_ready2, State).

%% 选拔赛 竞猜下注
score_guess(timeout, State = #champion_state{round = Round}) ->
    ?INFO("选拔赛进入对战阶段:~w", [State#champion_state.round]),
    score_combat(Round),
    Timeout = ?arena_cluster_champion_time_score_fight,
    self() ! {notify_state, 0},
    util:set_ms_timer(combat_end_notify, 5000, {combat_end_notify, timeout}),
    continue(score_fight, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_fight}, Timeout * 1000));
score_guess(_Any, State) ->
    continue(score_guess, State).

%% 选拔赛 战斗
score_fight(timeout, State = #champion_state{round = Round}) ->
    sys_env:set(arena_cluster_champion_set_formation, ?true),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, set, [arena_cluster_champion_set_formation, ?true]),
    guess_stat(0, State),
    RankL = arena_cluster_champion_lib:list_rank(100),
    d_ets_lib:save_ets(arena_cluster_champion_ext, {rank_list, RankL}),
    ?INFO("选拔赛对战完成:~w combat_num=~w", [State#champion_state.round, get(combat_num)]),
    self() ! {notify_state, 1},
    case Round of 
        ?arena_cluster_champion_max_round_score -> %% 选拔赛结束
            ?INFO("选拔赛结束，进入32强比赛时间:~w", [Round]),
            Timeout = ?arena_cluster_champion_time_champion_ready,
            StepStatusTime = date:unixtime() + step_time(?arena_cluster_champion_step_64),
            NewState = State#champion_state{round = 1, round_status = ?arena_champion_round_status_ready, step = ?arena_cluster_champion_step_64, step_status = 1, step_status_time = StepStatusTime},
            L = champion_match2(64, 1, NewState),
            [d_ets_lib:save_ets(arena_cluster_champion_ext, {{champion_32, Group}, L1}) || {Group, L1} <- L],
            [d_ets_lib:save_ets(arena_cluster_champion_ext, {{champion_32_temp, Group}, L1}) || {Group, L1} <- L],
            [[ets:update_element(arena_cluster_champion_role, RoleId, {#arena_champion_role.group32, Group}) || #champion_32_pk{id = RoleId} <- L1] || {Group, L1} <- L],
            self() ! {notify_state, 1},
            notice_msg(champion_start, #{}),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [champion_start, #{}]),
            %% 保存一份32强参赛数据 用于任务触发
            RL0 = [arena_cluster_champion_lib:rank_roleid(Rank) || Rank <- lists:seq(1, 32)],
            sys_env:save(arena_cluster_champion_32_ids, RL0),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, save, [arena_cluster_champion_32_ids, RL0]),
            role_group:apply(world, {arena_cluster_champion_lib, trigger, [arena_cluster_champion_32]}),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, role_group, apply, [world, {arena_cluster_champion_lib, trigger, [arena_cluster_champion_32]}]),

            continue(champion_ready, set_state_timeout(NewState, Timeout * 1000));
        _ -> %% 选拔赛下一场
            NewState = State#champion_state{round = Round + 1, round_status = ?arena_champion_round_status_ready},
            score_match(NewState),
            ?INFO("选拔赛匹配对手完成, 进入回合：~w", [Round + 1]),
            Timeout = ?arena_cluster_champion_time_score_ready,
            continue(score_ready, set_state_timeout(NewState, Timeout * 1000)) 
    end;
score_fight(_Any, State) ->
    continue(score_fight, State).

%% 32强冠军赛 准备
champion_ready(timeout, State) ->
    ?INFO("32强进入竞猜阶段,step:~w, round:~w", [State#champion_state.step, State#champion_state.round]),
    sys_env:set(arena_cluster_champion_set_formation, ?false),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, set, [arena_cluster_champion_set_formation, ?false]),
    Timeout = 2,
    continue(champion_ready2, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_guess}, Timeout * 1000));
champion_ready(_Any, State) ->
    continue(champion_ready, State).

%% 32强冠军赛 准备
champion_ready2(timeout, State) ->
    ?INFO("32强进入竞猜阶段,step:~w, round:~w", [State#champion_state.step, State#champion_state.round]),
    sys_env:set(arena_cluster_champion_set_formation, ?false),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, set, [arena_cluster_champion_set_formation, ?false]),
    champion_pre_load_combat_fighter(State),
    guess_score_supply(arena_cluster_champion_data:get_const(guess_number2), State),
    select_guess(State),
    Timeout = ?arena_cluster_champion_time_champion_guess,
    self() ! {notify_state, 1},
    continue(champion_guess, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_guess}, Timeout * 1000));
champion_ready2(_Any, State) ->
    continue(champion_ready2, State).

%% 32强冠军赛 竞猜下注
champion_guess(timeout, State) ->
    ?INFO("32强进入对战阶段,step:~w, round:~w", [State#champion_state.step, State#champion_state.round]),
    put(combat_num, 0),
    champion_combat(State),
    Timeout = ?arena_cluster_champion_time_champion_fight,
    self() ! {notify_state, 0},
    util:set_ms_timer(combat_end_notify, 5000, {combat_end_notify, timeout}),
    continue(champion_fight, set_state_timeout(State#champion_state{round_status = ?arena_champion_round_status_fight}, Timeout * 1000));
champion_guess(_Any, State) ->
    continue(champion_guess, State).

%% 32强冠军赛 战斗
champion_fight(timeout, State = #champion_state{round = Round, step = Step}) ->
    ?INFO("32强对战完成,step:~w, round:~w, combat_num:~w", [Step, Round, get(combat_num)]),
    sys_env:set(arena_cluster_champion_set_formation, ?true),
    cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, sys_env, set, [arena_cluster_champion_set_formation, ?true]),
    champion_combat_check(State),
    guess_stat(0, State),
    RankL = arena_cluster_champion_lib:list_rank(100),
    d_ets_lib:save_ets(arena_cluster_champion_ext, {rank_list, RankL}),
    self() ! {notify_state, 1},
    case {Step, Round} of 
        {?arena_cluster_champion_step_64, ?arena_cluster_champion_max_round_64} ->
            ?INFO("64强比赛结束，进入8强"),
            StepStatusTime = date:unixtime() + step_time(?arena_cluster_champion_step_8),
            NewState = State#champion_state{step = ?arena_cluster_champion_step_8, step_status_time = StepStatusTime, round = 1, round_status = ?arena_champion_round_status_ready},
            [{_, L}] = champion_match(8, 0, NewState),
            d_ets_lib:save_ets(arena_cluster_champion_ext, {champion_4, L}),
            d_ets_lib:save_ets(arena_cluster_champion_ext, {champion_4_temp, L}),
            [d_ets_lib:clear_d_ets(arena_cluster_champion_ext, {champion_32_temp, Group}) || Group <- lists:seq(1, 8)],
            notice_msg(champion_4_start, #{}),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [champion_4_start, #{}]),
            Timeout = ?arena_cluster_champion_time_champion_ready,
            continue(champion_ready, set_state_timeout(NewState, Timeout * 1000));
        {?arena_cluster_champion_step_8, ?arena_cluster_champion_max_round_8} ->
            ?INFO("4强比赛结束", []),
            RankTopL = arena_cluster_champion_lib:list_rank(3),
            Now = date:unixtime(),
            d_ets_lib:clear_d_ets(arena_cluster_champion_result),
            d_ets_lib:save_ets(arena_cluster_champion_ext, {rank_top, RankTopL}),
            d_ets_lib:save_ets(arena_cluster_champion_ext, {top_three, Now}),
            MaxNum = ets:info(arena_cluster_champion_role, size),
            rank_reward(1, MaxNum),
            save_result(1, MaxNum),
            mail_bet(),
%%            {Day, Hour, Minu, Sec} = ?arena_cluster_champion_time_champion_end,
            Timeout = date:now_diff(7, {0, 0, 0}) - ?minu_s(5),
            NewState = set_state_timeout(State#champion_state{round = 0, round_status = 0, step_status = 2, step_status_time = Now + Timeout}, Timeout * 1000),
            activity_global:set_and_push(?activity_arena_cluster_champion, ?activity_status_end, [0]),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, activity_global, set_and_push, [?activity_arena_cluster_champion, ?activity_status_end, [0]]),
            d_ets_lib:clear_d_ets(arena_cluster_champion_ext, champion_4_temp),
            role_group:apply(world, {arena_cluster_champion, push_top_three, []}),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, role_group, apply, [world, {arena_cluster_champion, push_top_three, []}]),
            notice_msg(champion_end, #{}),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [champion_end, NewState]),
            ets:delete_all_objects(arena_cluster_champion_formation),
            ets:delete_all_objects(arena_cluster_champion_formation_info),
            save_state(champion_end, NewState),
            continue(champion_end, NewState);
        _ ->
            NewState = State#champion_state{round = Round + 1, round_status = ?arena_champion_round_status_ready},
            notice_msg(champion_round_start, NewState),
            cluster_dynamic_group:group_other_cast(?cluster_group_type_normal, ?MODULE, notice_msg, [champion_round_start, NewState]),
            put(pk_list, []),
            self() ! load_pk_info,
            gen_next_champion_pk(NewState),
            ?INFO("32强进入下回合,step:~w, round:~w", [Step, Round + 1]),
            Timeout = ?arena_cluster_champion_time_champion_ready,
            continue(champion_ready, set_state_timeout(NewState, Timeout * 1000)) 
    end;
champion_fight(_Any, State) ->
    continue(champion_fight, State).

%% @doc 冠军赛结束
champion_end(timeout, State) ->
    ?INFO("周冠军赛结束,信息清理处理", []),
    [combat_replay_mgr:dec_replay_reference(ReplayId) || {ReplayId} <- ets:tab2list(arena_cluster_champion_replay)],
    d_ets_lib:clear_d_ets(arena_cluster_champion_replay),
    [d_ets_lib:clear_d_ets(arena_cluster_champion_ext, {champion_32, Group}) || Group <- lists:seq(1, 8)],
    d_ets_lib:clear_d_ets(arena_cluster_champion_ext, champion_4),
    d_ets_lib:clear_d_ets(arena_cluster_champion_bet),
    d_ets_lib:clear_d_ets(arena_cluster_champion_pk),
    d_ets_lib:clear_d_ets(arena_cluster_champion_role_log),
    d_ets_lib:clear_d_ets(arena_cluster_champion_role),
    ets:delete_all_objects(arena_cluster_champion_rank),
    ?INFO("周冠军赛结束,信息清理处理完成", []),
    Timeout = date:now_diff(7, ?arena_cluster_champion_time_score_start),
    NewState = set_state_timeout(State#champion_state{step = 0, step_status = 0, season_start_time = 0, season_end_time = 0, step_status_time = 0}, Timeout * 1000),
    save_state(idle, NewState),
    self() ! init_next_season_time,
    self() ! {notify_state, 1},
    continue(idle, NewState);
champion_end(_Any, State) ->
    continue(champion_end, State).

%% @doc 初始化机器人数据
init_robot(Rank, N, BasePower, BaseLev, BaseScore) when Rank =< ?arena_cluster_champion_max_num ->
    RobotType = arena_cluster_champion_data:get_robot_type(BasePower),
    case arena_cluster_champion_data:get_robot({RobotType, N}) of
        Data = #{robot := _RobotIds, robot_power := _RobotPowers, robot_lev := _RobotLevs, score := Score} ->
            R = gen_robot_champion_role(Data, BasePower, BaseLev, Rank, N, max(0, BaseScore - Score)),
            d_ets_lib:save_ets(arena_cluster_champion_role, R),
            ets:insert(arena_cluster_champion_rank, #arena_champion_rank{rank = Rank, old_rank = Rank, score = R#arena_champion_role.score, id = {N, ?arena_cluster_champion_robot_srvid}}),
            init_robot(Rank + 1, N + 1, BasePower, BaseLev, BaseScore);
        _ ->
            ?ERR("查找不到机器人数据:rank:~w, id:~w", [Rank, N])
    end;
init_robot(_Rank, _N, _BasePower, _BaseLev, _BaseScore) -> 
    ok.
gen_robot_champion_role(#{robot := RobotIds, robot_power := RobotPowers, robot_lev := RobotLevs}, BasePower, BaseLev, Rank, N, BaseScore) ->
    Score = round(arena_cluster_champion_data:get_const(score_arg) * BaseScore / 1000),
    {MinRatio, MaxRatio} = util:rand_list(RobotPowers),
    PowerRatio = util:rand(MinRatio, MaxRatio),
    Power = round(BasePower * PowerRatio / 1000),
    Name1 = util:rand_list(random_name_data:arena_list(1)),
    Name2 = util:rand_list(random_name_data:arena_list(2)),
    Name3 = util:rand_list(random_name_data:arena_list(3)),
    Name = <<Name1/binary, Name2/binary, Name3/binary>>,
    Sex = util:rand(0, 1),
    Face = util:rand_list(arena_cluster_champion_data:get_const(face_list)),
    LookId = util:rand_list(arena_cluster_champion_data:get_const(look_list)),
    RobotId = util:rand_list(RobotIds),
    {MinLev, MaxLev} = util:rand_list(RobotLevs),
    Lev = min(max(10, BaseLev + util:rand(MinLev, MaxLev)), ?max_lev),
    Group = (Rank - 1) rem ?arena_cluster_champion_max_group + 1,
    #arena_champion_role{id = {N, ?arena_cluster_champion_robot_srvid}, name = Name, sex = Sex, face = Face, old_rank = Rank, rank = Rank, robot_id = RobotId, power = Power, max_power = Power, lookid = LookId, group = Group, lev = Lev, old_score = BaseScore, score = Score}.

%% @doc 选拔赛对手匹配
score_match(State) ->
    put(pk_list, []),
    self() ! load_pk_info,
    L1 = ets:tab2list(arena_cluster_champion_role),
    L = util:keys_sort([#arena_champion_role.power, #arena_champion_role.max_power], L1),
    score_match_group(1, State, L).
score_match_group(N, State, L = [_ | _]) when N =< 8 ->
    {L1, L2} = lists:partition(fun(#arena_champion_role{group = Group}) -> N =:= Group end, L),
    do_score_match_group(L1, L1, 1, State),
    score_match_group(N + 1, State, L2);
score_match_group(_N, _State, _L) ->
    ok.
do_score_match_group([], _L, _Rank, _State) -> 
    ok;
do_score_match_group([R = #arena_champion_role{id = Id} | T], L, Rank, State = #champion_state{round = Round}) ->
    #{rank := Ranks} = arena_cluster_champion_data:get_score_match({Round, Rank}),
    {MinRank, MaxRank} = util:rand_list(Ranks),
    PKRoleIds = 
    case arena_cluster_champion_lib:get_pk(Id) of
        {ok, #champion_pk{b_id = LastId, pk_rlist = PkList1}} -> [LastId | PkList1];
        _ -> []
    end,
    R2 = case do_score_match_find(L, MinRank, MaxRank, [get({matched,Id}),Id | PKRoleIds], [], 1) of
        undefined -> 
            ?ERR("根据配置无法匹配到玩家,id=~w rank=~w, min_rank=~w, max_rank=~w, round=~w pkroleid=~w", [Id, Rank, MinRank, MaxRank, Round, PKRoleIds]),
            util:rand_list(L);
        GetR -> GetR 
    end,
    PK = convert_pk(State, 1, 0, 0, 0, R, R2),
    d_ets_lib:save_ets(arena_cluster_champion_pk, PK#champion_pk{pk_rlist = PKRoleIds}),
    do_score_match_group(T, L, Rank + 1, State).
do_score_match_find([], _Min, _Max, _ExcludeRoleIds, L, _Rank) ->
    util:rand_list(L);
do_score_match_find([R = #arena_champion_role{id = Id} | T], Min, Max, ExcludeRoleIds, L, Rank) when Rank >= Min andalso Rank =< Max ->
    case lists:member(Id, ExcludeRoleIds) of 
        true ->  %% 排除对象
            do_score_match_find(T, Min, Max, ExcludeRoleIds, L, Rank + 1);
        false ->
            do_score_match_find(T, Min, Max, ExcludeRoleIds, [R | L], Rank + 1)
    end;
do_score_match_find([_ | T], Min, Max, ExcludeRoleIds, L, Rank) ->
    do_score_match_find(T, Min, Max, ExcludeRoleIds, L, Rank + 1).

%% 生成PK信息
convert_pk(#champion_state{step = Step, round = Round}, IsGuess, Group, APos, BPos, #arena_champion_role{id = Id, name = Name, power = Power, max_power = MaxPower, lev = Lev, gid = Gid, gname = Gname, face = Face, avatar_id = AvatarId, sex = Sex, robot_id = RobotId}, #arena_champion_role{id = Id2, name = Name2, lev = Lev2, power = Power2, max_power = MaxPower2, robot_id = RobotId2, sex = Sex2, gid = Gid2, gname = Gname2, face = Face2, avatar_id = AvatarId2}) ->
    put({matched,Id2}, Id),
    put({pos,Group,APos}, Id), %% 快速转换索引
    put(pk_list, [Id | get(pk_list)]),
    #champion_pk{id = Id, group = Group, is_guess = IsGuess, a_pos = APos, a_id = Id, a_name = Name, a_lev = Lev, a_power = Power, a_max_power = MaxPower, a_gid = Gid, a_gname = Gname, a_face = Face, a_avatar_id = AvatarId, a_sex = Sex, a_robot_id = RobotId, b_pos = BPos, b_id = Id2, b_name = Name2, b_lev = Lev2, b_power = Power2, b_max_power = MaxPower2, b_sex = Sex2, b_robot_id = RobotId2, b_gid = Gid2, b_gname = Gname2, b_face = Face2, b_avatar_id = AvatarId2, diff_power = abs(Power - Power2), step = Step, round = Round}.

%% 32/4强匹配处理
champion_match(Num, Group, State) ->
    put(pk_list, []),
    self() ! load_pk_info,
    RL0 = arena_cluster_champion_lib:list_rank(Num),
    RL = util:shuffle(RL0),
    {L1, L2} = lists:partition(fun(#arena_champion_role{rank = Rank}) -> Rank rem 2 =:= 1 end, RL),
    ?INFO("获取~w强数据:~w:~w", [Num, length(L1), length(L2)]),
    do_champion_match(L1, L2, 1, State, [{Group, []}]).
do_champion_match([], [], _, _State, L) ->
    L;
do_champion_match(L1, L2, 9, State, L) ->
    do_champion_match(L1, L2, 1, State, [{length(L)+1, []} | L]);
do_champion_match([R1 = #arena_champion_role{id = Id1, name = Name1, sex = Sex1, lev = Lev1, face = Face1, max_power = MaxPower1, face_update_time = FaceUpdateTime1, face_file = FaceFile1} | T1], [R2 = #arena_champion_role{id = Id2, name = Name2, sex = Sex2, face = Face2, lev = Lev2, max_power = MaxPower2, face_update_time = FaceUpdateTime2, face_file = FaceFile2} | T2], N, State, [{Group, L1} | T]) ->
    PK1 = #champion_32_pk{id = Id1, name = Name1, lev = Lev1, sex = Sex1, face = Face1, pos = N, max_power = MaxPower1, face_update_time = FaceUpdateTime1, face_file = FaceFile1},
    PK2 = #champion_32_pk{id = Id2, name = Name2, lev = Lev2, sex = Sex2, face = Face2, pos = N + 1, max_power = MaxPower2, face_update_time = FaceUpdateTime2, face_file = FaceFile2},
    d_ets_lib:save_ets(arena_cluster_champion_pk, convert_pk(State, 1, Group, N, N + 1, R1, R2)),
    d_ets_lib:save_ets(arena_cluster_champion_pk, convert_pk(State, 0, Group, N + 1, N, R2, R1)),
    do_champion_match(T1, T2, N + 2, State, [{Group, [PK2, PK1 | L1]} | T]).

%% 跨服64强匹配处理
champion_match2(Num, Group, State) ->
    put(pk_list, []),
    self() ! load_pk_info,
    RL08 = arena_cluster_champion_lib:list_rank(1, 8),
    RL8 = util:shuffle(RL08),
    RL0 = arena_cluster_champion_lib:list_rank(9, Num),
    RL = util:shuffle(RL0),
    ?INFO("获取~w强数据:~w:~w", [Num, length(RL8), length(RL)]),
    do_champion_match2(RL8, RL, State, Group, []).
do_champion_match2([], [], _State, _Group, L) ->
    L;
do_champion_match2([R1 | L1], [R2, R3, R4, R5, R6, R7, R8 | L2], State, Group, T) ->
    RandList = util:shuffle([R1, R2, R3, R4, R5, R6, R7, R8]),
    {T1, T2} = list_util:split(4, RandList),
    T3 = do_champion_match(T1, T2, 1, State, [{Group, []}]),
    do_champion_match2(L1, L2, State, Group + 1, T3 ++ T).

%% 32强、4强 PK信息生成
gen_next_champion_pk(State = #champion_state{step = ?arena_cluster_champion_step_64}) ->
    [do_gen_next_champion_pk(Group, State, arena_cluster_champion_lib:get_ext({champion_32_temp, Group}, []), State) || Group <- lists:seq(1, 8)];
gen_next_champion_pk(State) ->
    do_gen_next_champion_pk(0, State, arena_cluster_champion_lib:get_ext(champion_4_temp, []), State).
do_gen_next_champion_pk(Group, State, L, #champion_state{step = Step, round = Round}) ->
    PosL = step_round_combat_pos(Step, Round),
    [do_gen_next_champion_pk_(Group, State, Pos1, lists:keyfind(Pos1, #champion_32_pk.pos, L), Pos2, lists:keyfind(Pos2, #champion_32_pk.pos, L), L) || {Pos1, Pos2} <- PosL].
do_gen_next_champion_pk_(Group, State, Pos1, #champion_32_pk{id = Id1}, Pos2, #champion_32_pk{id = Id2}, _L) ->
    {ok, R1} = arena_cluster_champion_lib:get_role(Id1),
    {ok, R2} = arena_cluster_champion_lib:get_role(Id2),
    d_ets_lib:save_ets(arena_cluster_champion_pk, convert_pk(State, 1, Group, Pos1, Pos2, R1, R2)),
    d_ets_lib:save_ets(arena_cluster_champion_pk, convert_pk(State, 0, Group, Pos2, Pos1, R2, R1));
do_gen_next_champion_pk_(_Group, _State, _Pos1, _R1, _Pos2, _R2, L) ->
    ?ERR("产生PK信息失败：group:~w ~w:~w pk ~w:~w, list=~w", [_Group, _Pos1, _R1, _Pos2, _R2, L]).

%% @doc 更新竞技排行榜
update_rank(ArenaRole = #arena_champion_role{rank = 1 = Rank, old_rank = OldRank, id = RoleId, score = Score, score_32 = Score32}) ->
    d_ets_lib:save_ets(arena_cluster_champion_role, ArenaRole),
    ets:insert(arena_cluster_champion_rank, #arena_champion_rank{rank = Rank, old_rank = OldRank, id = RoleId, score = Score, score_32 = Score32});
update_rank(ArenaRole = #arena_champion_role{rank = Rank, old_rank = OldRank, score = Score, score_32 = Score32, id = RoleId}) ->
    case ets:lookup(arena_cluster_champion_rank, Rank - 1) of
        [#arena_champion_rank{id = RoleId2, score = Score2, score_32 = Score32_2, old_rank = OldRank2}] when Score + Score32 > Score2 + Score32_2 orelse (Score + Score32 =:= Score2 + Score32_2 andalso OldRank2 > OldRank) -> %% 名次向前进
            ets:insert(arena_cluster_champion_rank, #arena_champion_rank{rank = Rank, id = RoleId2, old_rank = OldRank2, score = Score2, score_32 = Score32_2}),
            ets:update_element(arena_cluster_champion_role, RoleId2, {#arena_champion_role.rank, Rank}),
            update_rank(ArenaRole#arena_champion_role{rank = Rank - 1});
        _ ->
            d_ets_lib:save_ets(arena_cluster_champion_role, ArenaRole),
            ets:insert(arena_cluster_champion_rank, #arena_champion_rank{rank = Rank, old_rank = OldRank, id = RoleId, score = Score, score_32 = Score32})
    end.

%% @doc 玩家战斗数据预生处理
score_pre_load_combat_fighter(Round) ->
    L = ets:match_object(arena_cluster_champion_pk, #champion_pk{ret = 0, round = Round, _ = '_'}),
    [begin 
         do_pre_load_combat_fighter(AId),
         do_pre_load_combat_fighter(BId) 
     end || #champion_pk{a_id = AId, b_id = BId} <- L],
    ok.

%% 在线玩家阵法预存处理
do_pre_load_combat_fighter({_, ?arena_cluster_champion_robot_srvid}) -> skip;
do_pre_load_combat_fighter({Rid, SrvId}) ->
    role_lib:cast(by_id, {Rid, SrvId}, {?MODULE, apply_pre_load_combat_fighter, []});
do_pre_load_combat_fighter(_) ->
    ok.

%% 更新战斗数据
update_combat_fighter(Robot = #role_robot{id = RoleId, name = Name}) ->
    case catch ets:member(arena_cluster_champion_formation, RoleId) of 
        true ->
            ?INFO("~ts=== update_combat_fighter", [Name]),
            gen_fight_objects(Robot);
        _ -> skip 
    end.

apply_pre_load_combat_fighter(Role) ->
    sync_role(Role, power),
    case role_robot:sync_role(Role) of 
        {ok, Robot} ->
            ?INFO("~ts=== apply_pre_load_combat_fighter", [Role#role.name]),
            gen_fight_objects(Robot);
        _ -> skip 
    end,
    ok.

%% @doc 选拔赛战斗
score_combat(Round) ->
    GuessId = get(guess_roleid),
    L = ets:match_object(arena_cluster_champion_pk, #champion_pk{ret = 0, round = Round, _ = '_'}),
    put(combat_num, length(L)),
    GmCmd = get(gm_combat_info),
    [spawn(fun() -> do_score_combat_(R, GuessId, Round, GmCmd) end) || R <- L].
do_score_combat_(#champion_pk{a_id = {_, ?arena_cluster_champion_robot_srvid} = Id}, GuessId, Round, _GmCmd) when Id =/= GuessId -> %% 机器人战斗 不是竞猜对象 直接随机结算
    ets:delete(arena_cluster_champion_pk, Id),
    case util:rand(1, 1000) > 500 of
        true ->
            info({add_score, Id, 0});
        _ ->
            #{score := AddScoreT} = arena_cluster_champion_data:get_score_match({Round, 1}),
            AddScore = round(AddScoreT * arena_cluster_champion_data:get_const(robot_win_score) * 0.001),
            info({add_score, Id, AddScore})
    end;
do_score_combat_(R = #champion_pk{a_id = Id, a_name = Name, b_name = TarName, a_max_power = Power1, b_max_power = Power2}, _GuessId, Round, GmCmd) ->
    {AFormationType, AFormationLev, AtkList} = gen_fight_objects(Id),
    {BFormationType, BFormationLev, DefList} = gen_fight_objects(R),
    ReplayInfo0 = replay_hall:convert(#replay_info{ext = [{is_guess, Id =:= get(guess_roleid)}]}, a, R, #{formation_type => AFormationType}),
    ReplayInfo1 = replay_hall:convert(ReplayInfo0, b, R, #{formation_type=>BFormationType}),
    ReplayInfo = ReplayInfo1#replay_info{sec_type = 100 + Round},
    Args = #{on_role_combat_end => {?MODULE, async_fun_combat_over, [{score, Id, Name}]}, is_robot => 1, target_role_name => TarName, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], ext_args => [{save_replay,true}], replay_info => ReplayInfo, attack_power => Power1, defend_power => Power2},
    CombatRoles = [#combat_role{id = {0,sys_env:get(server_id)}, name = Name, pid = self()}],
    case combat_lib:start_pk(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, AtkList, DefList, CombatRoles, Args) of
        {ok, ComPid} -> 
            case GmCmd of undefined -> skip; _ -> erlang:send_after(20, ComPid, GmCmd) end;
        _Err ->
            ?MODULE:apply({?MODULE, async_fun_combat_over, [#combat{type = ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION}, #combat_result{result = ?COMBAT_RESULT_WIN, replay_info = [{<<>>,0}]}, {score, Id, Name}]}),
            ?ERR("~w=start_combat_err===>~w", [Id, _Err])
    end.

%% 32强、4强战斗预生成处理
champion_pre_load_combat_fighter(State = #champion_state{step = ?arena_cluster_champion_step_64}) ->
    [do_champion_pre_load_combat_fighter(Group, arena_cluster_champion_lib:get_ext({champion_32_temp, Group}, []), State) || Group <- lists:seq(1, 8)];
champion_pre_load_combat_fighter(State) ->
    do_champion_pre_load_combat_fighter(0, arena_cluster_champion_lib:get_ext(champion_4_temp, []), State).
do_champion_pre_load_combat_fighter(_Group, L, #champion_state{step = Step, round = Round}) ->
    PosL = step_round_combat_pos(Step, Round),
    [begin 
         do_champion_pre_load_combat_fighter_(lists:keyfind(Pos1, #champion_32_pk.pos, L)), 
         do_champion_pre_load_combat_fighter_(lists:keyfind(Pos2, #champion_32_pk.pos, L)) 
     end || {Pos1, Pos2} <- PosL].

do_champion_pre_load_combat_fighter_(#champion_32_pk{id = Id}) -> 
    do_pre_load_combat_fighter(Id);
do_champion_pre_load_combat_fighter_(_) ->
    ok.

%% 32强、4强战斗处理
champion_combat(State = #champion_state{step = ?arena_cluster_champion_step_64}) ->
    [do_champion_combat(Group, arena_cluster_champion_lib:get_ext({champion_32_temp, Group}, []), State) || Group <- lists:seq(1, 8)];
champion_combat(State) ->
    do_champion_combat(0, arena_cluster_champion_lib:get_ext(champion_4_temp, []), State).
do_champion_combat(Group, L, #champion_state{step = Step, round = Round}) ->
    PosL = step_round_combat_pos(Step, Round),
    put(combat_num, get(combat_num) + length(PosL)),
    GmCmd = get(gm_combat_info),
    [spawn(fun() -> do_champion_combat_(Group, Step, Round, lists:keyfind(Pos1, #champion_32_pk.pos, L), lists:keyfind(Pos2, #champion_32_pk.pos, L), GmCmd) end) || {Pos1, Pos2} <- PosL].
do_champion_combat_(Group, Step, Round, R1 = #champion_32_pk{pos = Pos1, id = Id1, name = Name1, max_power = Power1}, R2 = #champion_32_pk{pos = Pos2, id = Id2, name = Name2, max_power = Power2}, GmCmd) ->
    {AFormationType, AFormationLev, AtkList} = gen_fight_objects(Id1),
    {BFormationType, BFormationLev, DefList} = gen_fight_objects(Id2),
    {ASpriteLev, ASprites} = get_sprite_info(AtkList),
    {BSpriteLev, BSprites} = get_sprite_info(DefList),
    ReplayInfo0 = replay_hall:convert(#replay_info{ext = [{is_guess, lists:member(get(guess_roleid), [Id1,Id2])}]}, a, R1, #{formation_type => AFormationType, sprite_lev => ASpriteLev, sprites => ASprites}),
    ReplayInfo1 = replay_hall:convert(ReplayInfo0, b, R2, #{formation_type=>BFormationType, sprite_lev => BSpriteLev, sprites => BSprites}),
    ReplayInfo = ReplayInfo1#replay_info{sec_type = Step * 100 + Round},
    Args = #{on_role_combat_end => {?MODULE, async_fun_combat_over, [{champion, Group, Pos1, Pos2}]}, is_robot => 1, target_role_name => Name2, formation => [{?COMBAT_GROUP_A, AFormationType, AFormationLev}, {?COMBAT_GROUP_B, BFormationType, BFormationLev}], ext_args => [{save_replay,true}], replay_info => ReplayInfo, attack_power => Power1, defend_power => Power2},
    CombatRoles = [#combat_role{id = {0,sys_env:get(server_id)}, name = Name1, pid = self()}],
    case combat_lib:start_pk(?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, AtkList, DefList, CombatRoles, Args) of
        {ok, ComPid} ->
            case GmCmd of undefined -> skip; _ -> erlang:send_after(20, ComPid, GmCmd) end;
        _Err ->
            ?ERR("~w pk ~w=start_combat_err===>~w", [Id1, Id2, _Err])
    end;
do_champion_combat_(_Group, _Step, _Round, _R1, _R2, _GmCmd) ->
    ?ERR("发起战斗失败：group:~w step:~w round:~w ~w pk ~w", [_Group, _Step, _Round, _R1, _R2]).
get_sprite_info(AtkList) ->
    case [FO || FO = #fight_object{object_type = ?FIGHT_TYPE_SPRITE} <- AtkList] of
        [#fight_object{lev = Lev, sprites = Sprites}] ->
            {Lev, Sprites};
        _ ->
            {0, []}
    end.

%% 32强、4强战斗结束检查处理(预防战斗异常中止，不能正常继续)
champion_combat_check(State = #champion_state{step = ?arena_cluster_champion_step_64}) ->
    [do_champion_combat_check(Group, State, arena_cluster_champion_lib:get_ext({champion_32_temp, Group}, []), State) || Group <- lists:seq(1, 8)],
    [d_ets_lib:save_ets(arena_cluster_champion_ext, {{champion_32, Group}, arena_cluster_champion_lib:get_ext({champion_32_temp, Group}, [])}) || Group <- lists:seq(1, 8)];
champion_combat_check(State) ->
    do_champion_combat_check(0, State, arena_cluster_champion_lib:get_ext(champion_4_temp, []), State),
    d_ets_lib:save_ets(arena_cluster_champion_ext, {champion_4, arena_cluster_champion_lib:get_ext(champion_4_temp, [])}).
do_champion_combat_check(Group, State, L, #champion_state{step = Step, round = Round}) ->
    PosL = step_round_combat_pos(Step, Round),
    [do_champion_combat_check_(Group, State, lists:keyfind(Pos1, #champion_32_pk.pos, L), lists:keyfind(Pos2, #champion_32_pk.pos, L)) || {Pos1, Pos2} <- PosL].
do_champion_combat_check_(Group, State, #champion_32_pk{pos = Pos1, ret = 0, replay_id = 0, max_power = Power1}, #champion_32_pk{pos = Pos2, ret = 0, replay_id = 0, max_power = Power2}) ->
    Result = util:if_true(Power1 >= Power2, ?COMBAT_RESULT_WIN, ?COMBAT_RESULT_LOSE),
    ?ERR("战斗异常结束，不能正常结算,group=~w, pos1=~w, pos2=~w, power1=~w, power2=~w, ret=~w", [Group, Pos1, Pos2, Power1, Power2, Result]),
    async_fun_combat_over(champion_fight, State, #combat{type = ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION}, #combat_result{result = Result, replay_info = [{<<>>,0}]}, {champion, Group, Pos1, Pos2});
do_champion_combat_check_(_Group, _State, _R1, _R2) ->
    ok.

%% 战斗结束统计
dec_combat_num() ->
    case put(combat_num, util:get(combat_num, 0) - 1) of
        1 -> 
            ?INFO("战斗统计完成"),
            util:set_ms_timer(combat_end_notify, 10, {combat_end_notify, finish});
        _ -> pass 
    end.

%% 当前回合对战信息
step_round_combat_pos(?arena_cluster_champion_step_8, 1) -> [{1,2},{3,4},{5,6},{7,8}];
step_round_combat_pos(?arena_cluster_champion_step_8, 2) -> [{9,10},{11,12}];
step_round_combat_pos(?arena_cluster_champion_step_8, 3) -> [{13,14}];
step_round_combat_pos(?arena_cluster_champion_step_64, 1) -> [{1,2},{3,4},{5,6},{7,8}];
step_round_combat_pos(?arena_cluster_champion_step_64, 2) -> [{9,10},{11,12}];
step_round_combat_pos(?arena_cluster_champion_step_64, 3) -> [{13,14}];
step_round_combat_pos(_, _) -> [].

%% @doc 选择竞猜对象
select_guess(State = #champion_state{step = Step, round = Round}) ->
    L1 = update_pk_info(State),
    %% {BaseMinPower, BaseMaxPower} = arena_cluster_champion_data:get_const(battel_guess),
    MatchPerPowers = arena_cluster_champion_data:get_const(battel_guess),
    ?INFO("竞技信息per_power=~w, len=~w size=~w", [MatchPerPowers, length(L1), ets:info(arena_cluster_champion_role, size)]),
    %% #champion_pk{a_id = RoleId, group = Group, a_pos = Pos, a_power = APower, b_power = BPower, diff_power = DiffPower} = 
    %% case [PK || PK = #champion_pk{is_guess = 1, diff_power = DiffPower} <- L1, BaseMinPower =< DiffPower andalso DiffPower =< BaseMaxPower] of 
    %%     [] -> do_select_guess_min_power(L1, BaseMinPower, BaseMaxPower, 9999999999, null);
    %%     L2 ->
    %%         case [PK || PK = #champion_pk{a_id = Aid, b_id = Bid} <- L2, not_robot(Aid) orelse not_robot(Bid)] of
    %%             L3 = [_ | _] -> util:rand_list(L3);
    %%             _ -> util:rand_list(L2)
    %%         end
    %% end,
    L2 = [R || R = #champion_pk{is_guess = 1} <- L1],
    #champion_pk{a_id = RoleId, a_name = AName, group = Group, b_name = BName, a_pos = Pos, a_power = APower, b_power = BPower, diff_power = DiffPower} = do_select_guess_range_per_power(MatchPerPowers, L2),
    Id = Step * 10 + Round,
    GuessInfo = {Group, Pos, Id, RoleId},
    put(guess_roleid, RoleId),
    put(guess_id, Id),
    put(guess_info, GuessInfo),
    put(guess_a_bet, 0),
    put(guess_b_bet, 0),
    put(guess_list, []),
    d_ets_lib:save_ets(arena_cluster_champion_ext, {guess_id, [RoleId, Id]}),
    ?INFO("本次竞猜信息:~w diff_power:~w, a_power:~w, b_power:~w a_name=~ts b_name=~ts", [GuessInfo, DiffPower, APower, BPower, AName, BName]).

not_robot({_, SrvId}) -> not_robot(SrvId);
not_robot(<<>>) -> false;
not_robot(<<"robot">>) -> false;
not_robot(_) -> true.

%% 获取战力范围
do_select_guess_range_per_power([], L) ->
    case do_select_guess_min_power(L, 0, 0, 9999999999, null) of 
        null ->
            ?INFO("没有找到双方都满5个英雄的队伍，只能不管队伍人数了", []),
            case [PK || PK = #champion_pk{a_id = Aid, b_id = Bid} <- L, not_robot(Aid) orelse not_robot(Bid)] of
                L2 = [_ | _] ->
                    do_select_guess_min_power2(L2, 0, 0, 9999999999, null);
                _ ->
                    do_select_guess_min_power2(L, 0, 0, 9999999999, null) 
            end;
        R ->
            R 
    end;
do_select_guess_range_per_power([{MinPerPower, MaxPerPower} | T], L) ->
    case [PK || PK = #champion_pk{is_guess = 1, diff_power = DiffPower, a_plist = APlist, b_plist = BPlist, a_power = APower, b_power = BPower} <- L, 
                length(APlist) >= 5, length(BPlist) >= 5,  %% 限制必须上阵5个英雄才进竞猜
                MinPerPower =< (DiffPower * 1000 / max(APower, BPower)),  
                MaxPerPower >= (DiffPower * 1000 / max(APower, BPower))] of 
        [] ->
            do_select_guess_range_per_power(T, L);
        [R1 | _] = L1 -> %% 战力差比现在数据 从中寻找星级差最小的
            ?INFO("战力匹配符合组:~w", [length(L1)]),
            do_select_guess_min_star(L1, 9999999999, R1)
    end.

%% 选择星级差范围最小的
do_select_guess_min_star([], _DiffStar, R) ->
    R;
do_select_guess_min_star([R1 = #champion_pk{a_plist = APlist, b_plist = BPlist} | T], DiffStar, R) ->
    AStarList = [Star || #{star := Star} <- APlist], %% A方英雄星级
    BStarList = [Star || #{star := Star} <- BPlist], %% B方英雄星级
    AvgAStar = lists:sum(AStarList) / length(APlist), %% A方英雄平均值
    AvgBStar = lists:sum(BStarList) / length(BPlist), %% B方英雄平均值
    MAStar = lists:sum([abs(Star-AvgAStar) || Star <- AStarList]) / length(APlist),
    MBStar = lists:sum([abs(Star-AvgBStar) || Star <- BStarList]) / length(BPlist),
    DiffStar1 = abs(MAStar - MBStar),
    ?DEBUG("AStarList=~w AvgAStar=~w MAStar=~w BStarList=~w AvgBStar=~w MBStar=~w  Diff:~w ~w", [AStarList, AvgAStar, MAStar, BStarList, AvgBStar, MBStar, DiffStar1, DiffStar]),
    case DiffStar1 < DiffStar of 
        true -> %% 本组合平均差更小
            do_select_guess_min_star(T, DiffStar1, R1);
        _ ->
            do_select_guess_min_star(T, DiffStar, R) 
    end.

%% @doc 获取最小战力差pk信息
do_select_guess_min_power([], _MinPower, _MaxPower, _DiffPower, R) ->
    R;
do_select_guess_min_power([R1 = #champion_pk{is_guess = 1, diff_power = Power, a_plist = APlist, b_plist = BPlist} | T], MinPower, MaxPower, DiffPower, R) when length(APlist) >= 5 andalso length(BPlist) >= 5 ->
    DiffPower1 = min(abs(Power - MinPower), abs(Power - MaxPower)),
    case DiffPower1 =< DiffPower of
        true -> do_select_guess_min_power(T, MinPower, MaxPower, DiffPower1, R1);
        _ -> do_select_guess_min_power(T, MinPower, MaxPower, DiffPower, R) 
    end;
do_select_guess_min_power([_ | T], MinPower, MaxPower, DiffPower, R) ->
    do_select_guess_min_power(T, MinPower, MaxPower, DiffPower, R).

do_select_guess_min_power2([], _MinPower, _MaxPower, _DiffPower, R) ->
    R;
do_select_guess_min_power2([R1 = #champion_pk{diff_power = Power} | T], MinPower, MaxPower, DiffPower, R) ->
    DiffPower1 = min(abs(Power - MinPower), abs(Power - MaxPower)),
    case DiffPower1 =< DiffPower of
        true -> do_select_guess_min_power2(T, MinPower, MaxPower, DiffPower1, R1);
        _ -> do_select_guess_min_power2(T, MinPower, MaxPower, DiffPower, R) 
    end.

%% 预加载指定角色
pre_load_role(RoleId) ->
    case role_lib:cast(by_id, RoleId, {?MODULE, sync_role, [all]}) of 
        ignore -> role_robot:get_role(RoleId);
        _ -> pass 
    end.

%% 更新PK信息
update_pk_info(#champion_state{step = Step, round = Round}) ->
    L = ets:match_object(arena_cluster_champion_pk, #champion_pk{ret = 0, step = Step, round = Round, _ = '_'}),
    [do_update_pk_info(I) || I <- L].
do_update_pk_info(PK = #champion_pk{a_id = {_, ?arena_cluster_champion_robot_srvid}, b_id = {_, ?arena_cluster_champion_robot_srvid}, a_plist = [_ | _], b_plist = [_ | _]}) -> %% 都是机器人 不需要再处理
    PK;
do_update_pk_info(PK) ->
    NewPK = update_pk_info_b(update_pk_info_a(PK)),
    case PK of
        NewPK -> pass; %% 数据没有变化 不保存处理
        _ ->
            d_ets_lib:save_ets(arena_cluster_champion_pk, NewPK)
    end,
    NewPK.

%% @doc 补全A方信息
update_pk_info_a(PK = #champion_pk{a_id = {_, ?arena_cluster_champion_robot_srvid}, a_plist = [_ | _]}) -> %% 机器人不需要更新
    PK;
update_pk_info_a(PK = #champion_pk{a_id = RoleId, a_robot_id = 0, a_plist = PList, a_time = Time, b_power = BPower}) -> 
    {ok, R = #arena_champion_role{power = Power, max_power = MaxPower, time = Time2}} = arena_cluster_champion_lib:get_role(RoleId),
    case Time =:= Time2 andalso PList =/= [] of
        true ->  PK;
        _ ->
            {FormationType, FormationLev, NewPList, SpriteLev, Sprites, FaceFile, FaceUpdateTime} = get_formation_info(R),
            PK#champion_pk{a_sprite_lev = SpriteLev, a_sprites = Sprites, a_formation_type = FormationType, a_formation_lev = FormationLev, a_plist = NewPList, a_power = Power, a_max_power = MaxPower, diff_power = abs(Power - BPower), a_time = Time2, a_face_file = FaceFile, a_face_update_time = FaceUpdateTime}
    end;
update_pk_info_a(PK = #champion_pk{a_id = ARoleId, a_lev = Lev, a_robot_id = RobotId, a_max_power = Power, b_power = APower}) -> %% 机器人更新
    {FormationType, FormationLev, PList, SpriteLev, Sprites, FaceFile, FaceUpdateTime} = get_formation_info({ARoleId, Lev, RobotId, Power}),
    PK#champion_pk{a_sprite_lev = SpriteLev, a_sprites = Sprites, a_formation_type = FormationType, a_formation_lev = FormationLev, a_plist = PList, diff_power = abs(Power - APower), a_face_file = FaceFile, a_face_update_time = FaceUpdateTime}.

%% @doc 补全B方信息
update_pk_info_b(PK = #champion_pk{b_id = {_, ?arena_cluster_champion_robot_srvid}, b_plist = [_ | _]}) -> %% 机器人不需要更新
    PK;
update_pk_info_b(PK = #champion_pk{b_id = RoleId, b_robot_id = 0, b_plist = PList, b_time = Time, a_power = APower}) -> %% 真实玩家更新
    {ok, R = #arena_champion_role{power = Power, max_power = MaxPower, time = Time2}} = arena_cluster_champion_lib:get_role(RoleId),
    case Time =:= Time2 andalso PList =/= [] of 
        true -> PK;
        _ -> 
            {FormationType, FormationLev, NewPList, SpriteLev, Sprites, FaceFile, FaceUpdateTime} = get_formation_info(R),
            PK#champion_pk{b_sprite_lev = SpriteLev, b_sprites = Sprites, b_formation_type = FormationType, b_formation_lev = FormationLev, b_plist = NewPList, b_power = Power, b_max_power = MaxPower, diff_power = abs(Power - APower), b_time = Time2, b_face_file = FaceFile, b_face_update_time = FaceUpdateTime}
    end;
update_pk_info_b(PK = #champion_pk{b_id = BRoleId, b_lev = Lev, b_robot_id = RobotId, b_max_power = Power, a_power = APower}) -> %% 机器人更新
    {FormationType, FormationLev, PList, SpriteLev, Sprites, FaceFile, FaceUpdateTime} = get_formation_info({BRoleId, Lev, RobotId, Power}),
    PK#champion_pk{b_sprite_lev = SpriteLev, b_sprites = Sprites, b_formation_type = FormationType, b_formation_lev = FormationLev, b_plist = PList, diff_power = abs(Power - APower), b_face_file = FaceFile, b_face_update_time = FaceUpdateTime}.

%% @获取阵法信息
get_formation_info(#arena_champion_role{id = RoleId, robot_id = RobotId, lev = Lev, max_power = MaxPower}) when RobotId > 0 ->
    get_formation_info({RoleId, Lev, RobotId, MaxPower});
get_formation_info(#arena_champion_role{id = RoleId, name = Name, lev = Lev, max_power = MaxPower}) ->
    case role_robot:get_role(RoleId) of 
        {ok, Robot} ->
            get_formation_info(Robot);
        _ ->
            ?ERR("获取角色阵法信息失败:~w, ~ts", [RoleId, Name]),
            get_formation_info({RoleId, Lev, 10000, MaxPower})
    end;
get_formation_info({RoleId, Lev, RobotId, Power}) ->
    case ets:lookup(arena_cluster_champion_formation_info, RoleId) of 
        [{RoleId, FormationType, FormationLev, PList, SpriteLev, Sprites}] ->
            {FormationType, FormationLev, PList, SpriteLev, Sprites, <<>>, 0};
        _ ->
            Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
            Role = Role0#role{lev = Lev},
            #{formation := FormationType, partners := Partners, fight_objects := FightObjects} = robot:gen_fight_objects2(Role, RobotId, #{power => Power div 5}, RoleId),
            FormationLev = 1,
            PList = [#{id => Pos, pos => Pos, bid => PBid, lev => PLev, ext_data => [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}], quality => PQuality, star => PStar, break_lev => BreakLev, hurt => 0, behurt => 0, curt => 0, hp => HpMax, hp_max => HpMax, power => PPower} || #partner{id = Pos, resonate_lev = ResonateLev, bid = PBid, lev = PLev, star = PStar, quality = PQuality, break_lev = BreakLev, all_attr = #attr{hp_max = HpMax}, use_skin = UseSkin, power = PPower} <- Partners],
            case RoleId of 
                {_, ?arena_cluster_champion_robot_srvid} -> %% 机器人首次访问 锁定数据
                    ?DEBUG("机器人首次访问锁定数据处理：~w", [RoleId]),
                    ets:insert(arena_cluster_champion_formation, {RoleId, FormationType, FormationLev, FightObjects}),
                    ets:insert(arena_cluster_champion_formation_info, {RoleId, FormationType, FormationLev, PList, 0, []});
                _ -> skip 
            end,
            {FormationType, FormationLev, PList, 0, [], <<>>, 0}
    end;
get_formation_info(Robot = #role_robot{m_formation = #m_formation{}, partners = Partners}) ->
    {SpriteLev, Sprites} = sprite_tree:get_sprite_lev(Robot, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    #formation_sys{type = FormationType, pos_info = PosInfo} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    FormationLev = 1,
    Fun = fun(#formation_pos{id = Id, pos = Pos}) ->
                  #partner{lev = PLev, bid = PBid, use_skin = UseSkin, quality = PQuality, resonate_lev = ResonateLev, star = PStar, break_lev = BreakLev, all_attr = #attr{hp_max = HpMax}, power = PPower} = lists:keyfind(Id, #partner.id, Partners),
                  #{id => Id, pos => Pos, bid => PBid, lev => PLev, ext_data => [{?FIGHT_OBJECT_EXTRA_SKIN, UseSkin}, {?FIGHT_OBJECT_EXTRA_RESNATE_LEV, ResonateLev}], quality => PQuality, star => PStar, break_lev => BreakLev, hurt => 0, behurt => 0, curt => 0, hp => HpMax, hp_max => HpMax, power => PPower}
          end,
    {_, FaceFile, FaceUpdateTime} = role_face:face_info(Robot),
    {FormationType, FormationLev, [Fun(R) || R <- PosInfo], SpriteLev, Sprites, FaceFile, FaceUpdateTime}.

%% @doc 获取战斗者信息
gen_fight_objects(Id = {_, _}) ->
    {ok, R} = arena_cluster_champion_lib:get_role(Id),
    gen_fight_objects(R);
gen_fight_objects(R = #arena_champion_role{id = RoleId, name = Name, robot_id = 0}) ->
    case catch ets:lookup(arena_cluster_champion_formation, RoleId) of
        [{RoleId, FormationType, FormationLev, FL = [_ | _]}] ->
            ?DEBUG("缓存里已有阵法战斗信息，不再从机器人列表中获取:~ts", [Name]),
            {FormationType, FormationLev, FL};
        _ ->
            case role_robot:get_role(RoleId) of 
                {ok, Robot} ->
                    gen_fight_objects(Robot);
                _ ->
                    ?ERR("获取角色[~w][~ts]机器人数据失败", [RoleId, Name]),
                    gen_fight_objects(R#arena_champion_role{robot_id = 20000})
            end 
    end;
gen_fight_objects(#arena_champion_role{id = RoleId, name = _Name, lev = Lev, max_power = Power, robot_id = RobotId}) ->
    case catch ets:lookup(arena_cluster_champion_formation, RoleId) of
        [{RoleId, FormationType, FormationLev, FL = [_ | _]}] ->
            ?DEBUG("缓存里已有机器人阵法战斗信息，不再从机器人列表中获取:~ts", [_Name]),
            {FormationType, FormationLev, FL};
        _ ->
            #{formation := Formation} = robot_data:get(RobotId),
            FormationType = util:rand_list(Formation),
            FormationLev = 1,
            Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
            Role = Role0#role{lev = Lev},
            FL = robot:gen_fight_objects(Role, RobotId, #{power => Power div 5}, RoleId),
            ets:insert(arena_cluster_champion_formation, {RoleId, FormationType, FormationLev, FL}),
            {FormationType, FormationLev, FL} 
    end;
gen_fight_objects(PK = #champion_pk{b_id = RoleId, b_name = Name, b_robot_id = 0}) ->
    case catch ets:lookup(arena_cluster_champion_formation, RoleId) of
        [{RoleId, FormationType, FormationLev, FL = [_ | _]}] ->
            ?DEBUG("缓存里已有阵法战斗信息，不再从机器人列表中获取:~ts", [Name]),
            {FormationType, FormationLev, FL};
        _ ->
            case role_robot:get_role(RoleId) of 
                {ok, Robot} ->
                    gen_fight_objects(Robot);
                _ ->
                    ?ERR("获取角色[~w][~ts]机器人数据失败", [RoleId, Name]),
                    gen_fight_objects(PK#champion_pk{b_robot_id = 20000})
            end 
    end;
gen_fight_objects(#champion_pk{b_id = RoleId, b_name = _Name, b_lev = Lev, b_power = Power, b_robot_id = RobotId, b_formation_type = FormationType, b_formation_lev = FormationLev}) ->
    case catch ets:lookup(arena_cluster_champion_formation, RoleId) of
        [{RoleId, FormationType, FormationLev, FL = [_ | _]}] ->
            ?DEBUG("缓存里已有机器人阵法战斗信息，不再从机器人列表中获取:~ts", [_Name]),
            {FormationType, FormationLev, FL};
        _ ->
            Role0 = role_data:first_init(#role{id = {1, sys_env:get(server_id)}, type = robot}),
            Role = Role0#role{lev = Lev},
            FL = robot:gen_fight_objects(Role, RobotId, #{power => Power div 5}, RoleId),
            ets:insert(arena_cluster_champion_formation, {RoleId, FormationType, FormationLev, FL}),
            {FormationType, FormationLev, FL} 
    end;
gen_fight_objects(Robot = #role_robot{id = RoleId, m_formation = #m_formation{}, partners = Partners}) ->
    #formation_sys{type = FormationType, pos_info = PosInfo, hallows_id = HallowsId} = formation:get_sys_formation(Robot, ?FORMATION_SYS_TYPE_ARENA_CHAMPION),
    FormationLev = 1,
    #formation_data{pos = FightPos} = formation_data:get_formation(FormationType),
    Fun = fun(#formation_pos{id = Id, pos = Pos}) ->
          P = lists:keyfind(Id, #partner.id, Partners),
          FO1 = partner_lib:gen_fight_object(Robot, 0, P, combat_lib:is_leader(Pos), RoleId, ?true),
          Pos1 = list_util:keyfind(Pos, FightPos),
          FO1#fight_object{pos = Pos1}
          end,
    FL0 = sprite_tree:gen_fight_object_type(Robot, ?FORMATION_SYS_TYPE_ARENA_CHAMPION) ++ hallows_lib:gen_fight_object(Robot, HallowsId) ++ [Fun(R) || R <- PosInfo],
    FL = combat_attr:calc(FL0, ?COMBAT_TYPE_ARENA_CLUSTER_CHAMPION, Robot),
    case get_merge_status() of
        true ->
            catch ets:insert(arena_cluster_champion_formation, {RoleId, FormationType, FormationLev, FL});
        _ ->
            cluster_dynamic_group:cast_main(?cluster_group_type_normal, ets, insert, [arena_cluster_champion_formation, {RoleId, FormationType, FormationLev, FL}])
    end,
%%    ets:insert(arena_cluster_champion_formation, {RoleId, FormationType, FormationLev, FL}),
    {FormationType, FormationLev, FL}.

%% 战斗结束回调处理
async_fun_combat_over(score_fight, #champion_state{round = Round}, Combat = #combat{}, CombatResult = #combat_result{result = Result, replay_info = ReplayInfo, a_stat_info = AStatInfo, b_stat_info = BStatInfo}, {score, Id, Name}) ->
    dec_combat_num(),
    [{_, ReplayId} | _] = ReplayInfo,
    d_ets_lib:save_ets(arena_cluster_champion_replay, {ReplayId}),
    combat_replay_mgr:acc_replay_reference(ReplayId),
    catch do_fire_after_combat(Id, a, Combat, CombatResult),
    case arena_cluster_champion_lib:get_role(Id) of
        {ok, R = #arena_champion_role{robot_id = RobotId, score = Score, win = Win, combat_num = CombatNum}} when Result =:= ?COMBAT_RESULT_WIN ->
            #{score := AddScoreT} = arena_cluster_champion_data:get_score_match({Round, 1}),
            AddScore = util:if_true(RobotId == 0, AddScoreT, round(AddScoreT * arena_cluster_champion_data:get_const(robot_win_score) * 0.001)),
            ?DEBUG("对战结束 AddScore:~w, RobotId:~w, AddScoreT:~w, robot_win_score:~w, ~w", [AddScore, RobotId, AddScoreT, arena_cluster_champion_data:get_const(robot_win_score), round(AddScoreT * arena_cluster_champion_data:get_const(robot_win_score) * 0.001)]),
            update_pk_ret_info(Id, 1, ReplayId, 0, AStatInfo, BStatInfo, AddScore),
            update_rank(R#arena_champion_role{score = Score + AddScore, win = Win + 1, combat_num = CombatNum + 1});
        {ok, _R} ->
            ets:update_counter(arena_cluster_champion_role, Id, [{#arena_champion_role.combat_num, 1}, {#arena_champion_role.lose, 1}]),
            update_pk_ret_info(Id, 2, ReplayId, 0, AStatInfo, BStatInfo, 0),
            ?DEBUG("战斗结束:~w", [Id]);
        _ ->
            ?ERR("战斗结束,查找不到参赛成员信息:~w, ~ts", [Id, Name])
    end;
async_fun_combat_over(champion_fight, #champion_state{step = ?arena_cluster_champion_step_8}, Combat, CombatResult = #combat_result{result = Result, replay_info = ReplayInfo, a_stat_info = AStatInfo, b_stat_info = BStatInfo}, {champion, Group, Pos1, Pos2}) ->
    ?DEBUG("4强对战结束 pos1:~w, pos2:~w, ret:~w", [Pos1, Pos2, Result]),
    dec_combat_num(),
    L = arena_cluster_champion_lib:get_ext(champion_4_temp, []),
    PK1 = #champion_32_pk{id = Id1} = lists:keyfind(Pos1, #champion_32_pk.pos, L),
    PK2 = #champion_32_pk{id = Id2} = lists:keyfind(Pos2, #champion_32_pk.pos, L),
    [{_, ReplayId} | _] = ReplayInfo,
    catch do_fire_after_combat(Id1, a, Combat, CombatResult),
    catch do_fire_after_combat(Id2, b, Combat, CombatResult),

    d_ets_lib:save_ets(arena_cluster_champion_replay, {ReplayId}),
    combat_replay_mgr:acc_replay_reference(ReplayId),
    {NewPK1, NewPK2, NewPK} = 
    case Result of 
        ?COMBAT_RESULT_WIN ->
            update_pk_ret_info(Id1, 1, ReplayId, 10000 + Group * 1000 + Pos1, AStatInfo, BStatInfo, 0),
            update_pk_ret_info(Id2, 2, ReplayId, 0, BStatInfo, AStatInfo, 0),
            {ok, R1 = #arena_champion_role{score_32 = Score1, win = Win, combat_num = CombatNum}} = arena_cluster_champion_lib:get_role(Id1),
            update_rank(R1#arena_champion_role{score_32 = Score1 + 10000, win = Win + 1, combat_num = CombatNum + 1}),
            ets:update_counter(arena_cluster_champion_role, Id2, [{#arena_champion_role.combat_num, 1}, {#arena_champion_role.lose, 1}]),
            {PK1#champion_32_pk{ret = 1, replay_id = ReplayId}, PK2#champion_32_pk{ret = 2, replay_id = ReplayId}, PK1};
        _ ->
            update_pk_ret_info(Id1, 2, ReplayId, 10000 + Group * 1000 + Pos1, AStatInfo, BStatInfo, 0),
            update_pk_ret_info(Id2, 1, ReplayId, 0, BStatInfo, AStatInfo, 0),
            {ok, R2 = #arena_champion_role{score_32 = Score2, win = Win2, combat_num = CombatNum2}} = arena_cluster_champion_lib:get_role(Id2),
            update_rank(R2#arena_champion_role{score_32 = Score2 + 10000, win = Win2 + 1, combat_num = CombatNum2 + 1}),
            ets:update_counter(arena_cluster_champion_role, Id1, [{#arena_champion_role.combat_num, 1}, {#arena_champion_role.lose, 1}]),
            {PK1#champion_32_pk{ret = 2, replay_id = ReplayId}, PK2#champion_32_pk{ret = 1, replay_id = ReplayId}, PK2}
    end,
    L1 = lists:keyreplace(Pos1, #champion_32_pk.pos, L, NewPK1),
    L2 = lists:keyreplace(Pos2, #champion_32_pk.pos, L1, NewPK2),
%%    NewPos = case Pos1 of
%%        1 -> 5;
%%        3 -> 6;
%%        5 -> 7
%%    end,
    NewPos = case Pos1 of
         1 -> 9;
         3 -> 10;
         5 -> 11;
         7 -> 12;
         9 -> 13;
         11 -> 14;
         13 -> 15
     end,
    L3 = [NewPK#champion_32_pk{pos = NewPos} | L2],
    d_ets_lib:save_ets(arena_cluster_champion_ext, {champion_4_temp, L3});
async_fun_combat_over(champion_fight, #champion_state{}, Combat, CombatResult = #combat_result{result = Result, replay_info = ReplayInfo, a_stat_info = AStatInfo, b_stat_info = BStatInfo}, {champion, Group, Pos1, Pos2}) ->
    ?DEBUG("32强对战结束 group:~w, pos1:~w, pos2:~w, ret:~w", [Group, Pos1, Pos2, Result]),
    dec_combat_num(),
    L = arena_cluster_champion_lib:get_ext({champion_32_temp, Group}, []),
    PK1 = #champion_32_pk{id = Id1} = lists:keyfind(Pos1, #champion_32_pk.pos, L),
    PK2 = #champion_32_pk{id = Id2} = lists:keyfind(Pos2, #champion_32_pk.pos, L),
    catch do_fire_after_combat(Id1, a, Combat, CombatResult),
    catch do_fire_after_combat(Id2, b, Combat, CombatResult),

    [{_, ReplayId} | _] = ReplayInfo,
    d_ets_lib:save_ets(arena_cluster_champion_replay, {ReplayId}),
    combat_replay_mgr:acc_replay_reference(ReplayId),
    {NewPK1, NewPK2, NewPK} = 
    case Result of 
        ?COMBAT_RESULT_WIN ->
            update_pk_ret_info(Id1, 1, ReplayId, 10000 + Group * 1000 + Pos1, AStatInfo, BStatInfo, 0),
            update_pk_ret_info(Id2, 2, ReplayId, 0, BStatInfo, AStatInfo, 0),
            {ok, R1 = #arena_champion_role{score_32 = Score1, win = Win, combat_num = CombatNum}} = arena_cluster_champion_lib:get_role(Id1),
            update_rank(R1#arena_champion_role{score_32 = Score1 + 10000, win = Win + 1, combat_num = CombatNum + 1}),
            ets:update_counter(arena_cluster_champion_role, Id2, [{#arena_champion_role.combat_num, 1}, {#arena_champion_role.lose, 1}]),
            {PK1#champion_32_pk{ret = 1, replay_id = ReplayId}, PK2#champion_32_pk{ret = 2, replay_id = ReplayId}, PK1};
        _ ->
            update_pk_ret_info(Id1, 2, ReplayId, 10000 + Group * 1000 + Pos1, AStatInfo, BStatInfo, 0),
            update_pk_ret_info(Id2, 1, ReplayId, 0, BStatInfo, AStatInfo, 0),
            {ok, R2 = #arena_champion_role{score_32 = Score2, win = Win2, combat_num = CombetNum2}} = arena_cluster_champion_lib:get_role(Id2),
            update_rank(R2#arena_champion_role{score_32 = Score2 + 10000, win = Win2 + 1, combat_num = CombetNum2 + 1}),
            ets:update_counter(arena_cluster_champion_role, Id1, [{#arena_champion_role.combat_num, 1}, {#arena_champion_role.lose, 1}]),
            {PK1#champion_32_pk{ret = 2, replay_id = ReplayId}, PK2#champion_32_pk{ret = 1, replay_id = ReplayId}, PK2}
    end,
    L1 = lists:keyreplace(Pos1, #champion_32_pk.pos, L, NewPK1),
    L2 = lists:keyreplace(Pos2, #champion_32_pk.pos, L1, NewPK2),
    NewPos = case Pos1 of 
        1 -> 9;
        3 -> 10;
        5 -> 11;
        7 -> 12;
        9 -> 13;
        11 -> 14;
        13 -> 15
    end,
    L3 = [NewPK#champion_32_pk{pos = NewPos} | L2],
    d_ets_lib:save_ets(arena_cluster_champion_ext, {{champion_32_temp, Group}, L3});
async_fun_combat_over(_StateName, _ChampionState, _Combat, _CombatResult, _Arg) ->
    ?ERR("战斗结束处理失败，state_name=~w, _Arg:~w", [_StateName, _Arg]).

%% 战斗结束后计算触发
do_fire_after_combat(Id, AOrB, Combat, CombatResult) ->
    case role_query:local_pid(by_id, Id) of
        {ok, Pid} -> role:apply(async, Pid,{fun(R) ->
            NewR = feat_combat:combat_over_fire(R, AOrB, Combat, CombatResult),
            {ok, NewR}
            end});
        _ -> skip
    end.

%% @doc 更新PK结果信息
update_pk_ret_info(Id, Ret, ReplayId, CopyId, AStatInfo, BStatInfo, GetScore) ->
    case arena_cluster_champion_lib:get_pk(Id) of
        {ok, PK = #champion_pk{a_plist = APList, b_plist = BPList}} ->
            NewAPList = merge_partner_combat_info(APList, AStatInfo, []),
            NewBPList = merge_partner_combat_info(BPList, BStatInfo, []),
            PK1 = PK#champion_pk{score = GetScore, ret = Ret, replay_id = ReplayId, a_plist = NewAPList, b_plist = NewBPList},
            ?DEBUG("更新PK结果信息:id:~w, ret=~w, replay_id=~w, copy_id=~w", [Id, Ret, ReplayId, CopyId]),
            case Id of 
                {_, ?arena_cluster_champion_robot_srvid} -> %% 机器人 清理数据
                    ets:delete(arena_cluster_champion_pk, Id);
                _ -> 
                    Log = #champion_role_log{logs = Logs} = arena_cluster_champion_lib:get_log(Id),
                    N = length(Logs) + 1, 
                    NewLog = Log#champion_role_log{logs = [N | Logs]},
                    d_ets_lib:save_ets(arena_cluster_champion_role_log, NewLog),
                    d_ets_lib:save_ets(arena_cluster_champion_pk, PK1#champion_pk{id = {Id,N}}),
                    d_ets_lib:save_ets(arena_cluster_champion_pk, PK1)
            end,
            case Id =:= get(guess_roleid) of %% 当前是竞猜对象复制一个备份 供日志查看
                true ->
                    d_ets_lib:save_ets(arena_cluster_champion_ext, {guess_id, [get(guess_id)]}),
                    d_ets_lib:save_ets(arena_cluster_champion_pk, PK1#champion_pk{id = get(guess_id)});
                _ -> 
                    pass 
            end,
            case CopyId > 0 of 
                true -> %% 32强、4强需要备份
                    d_ets_lib:save_ets(arena_cluster_champion_pk, PK1#champion_pk{id = CopyId});
                _ -> 
                    pass 
            end;
        _ ->
            ?ERR("更新PK结果失败:~w", [Id])
    end.

%% @doc 合并伙伴战斗信息
merge_partner_combat_info([], _, List) ->
    lists:reverse(List);
merge_partner_combat_info([P = #{id := Id, bid := Bid} | T], StatInfo, List) ->
    case maps_util:keyfind(StatInfo, object_id, Id) of
        {ok, #{hurt := Hurt, curt := Curt, be_hurt := BeHurt, hp := Hp, hp_max := HpMax}} ->
            merge_partner_combat_info(T, StatInfo, [P#{hurt := Hurt, curt := Curt, behurt := BeHurt, hp := Hp, hp_max := HpMax} | List]);
        _ ->
            ?ERR("查找不到伙伴战斗信息,id=~w, bid=~w", [Id, Bid]),
            merge_partner_combat_info(T, StatInfo, [P | List])
    end.

%% 竞猜币补给处理
guess_score_supply(_BaseVal, #champion_state{step = ?arena_cluster_champion_step_score, round = 1}) -> ok;
%% guess_score_supply(BaseVal, #champion_state{step = ?arena_cluster_champion_step_32, round = 1}) ->
%%     L = ets:match(arena_cluster_champion_bet, #champion_bet{id = '$1', _ = '_'}),
%%     [ets:update_element(arena_cluster_champion_bet, RoleId, {#champion_bet.bet, BaseVal}) || [RoleId] <- L];
guess_score_supply(BaseVal, _State) ->
    [ets:update_counter(arena_cluster_champion_bet, RoleId, {#champion_bet.bet, BaseVal}) || {RoleId, _, _} <- util:get(guess_list, [])].

%% @doc 竞猜结算
guess_stat(BaseVal, State) ->
    erase(guess_roleid),
    case arena_cluster_champion_lib:get_pk(get(guess_id)) of
        {ok, #champion_pk{ret = Ret}} -> 
            ?DEBUG("结算竞猜信息:guess_id=~w, a_bet=~w, b_bet=~w", [get(guess_id), get(guess_a_bet), get(guess_b_bet)]),
            ABetRatio = calc_bet_ratio(get(guess_a_bet), get(guess_b_bet)),
            BBetRatio = calc_bet_ratio(get(guess_b_bet), get(guess_a_bet)),
            [do_guess_stat(I, Ret, BaseVal, ABetRatio, BBetRatio, State) || I <- get(guess_list)];
        _ ->
            ?ERR("查找不到竞猜对象信息:~w", [get(guess_id)]) 
    end.
do_guess_stat({RoleId, Target, Val}, Ret, BaseVal, ABetRatio, BBetRatio, #champion_state{step = Step, round = Round}) ->
    ValTime = util:if_true(Target =:= 1, ABetRatio, BBetRatio),
    GetVal = util:if_true(Target =:= Ret, round(Val * ValTime / 1000), 0),
    Bet = #champion_bet{bet = CanBet, logs = Logs} = arena_cluster_champion_lib:get_bet(RoleId),
    Log = lists:keyfind(get(guess_id), #champion_bet_log.id, Logs),
    Log1 = Log#champion_bet_log{get_bet = GetVal},
    NewLogs = lists:keyreplace(get(guess_id), #champion_bet_log.id, Logs, Log1),
    NewBet = Bet#champion_bet{bet = CanBet + GetVal + BaseVal, logs = NewLogs},

    GuessWinCount = length([win || #champion_bet_log{get_bet = GetValTemp} <- NewLogs, GetValTemp > 0]),
    catch cluster_lib:cast(element(2, RoleId), room_feat_mgr, info, [{evt_cluster_championships_bet_cont_win_day, RoleId, GuessWinCount}]),

    case GetVal > 0 of
        true ->
            role:pack_send(RoleId, 12742, {[{?assets_cluster_guess_coin, 0, GetVal, 0, 0}], Step * 10 + Round});
        _ ->
            skip
    end,
    d_ets_lib:save_ets(arena_cluster_champion_bet, NewBet).

%% 邮件通知所有玩家周冠军赛开始
mail_notify_start(Time) ->
    {{_Y, Month, Day}, {Hour, Minu, _}} = date:seconds_to_datetime(Time),
    GMail = #gmail{id = {arena_cluster,Day}, end_time = Time, subject = ?T("周冠军赛预告"), content = color:msg(?T("亲爱的冒险者大人：\n \n     新一期的周冠军赛将在本周日12:00-13:00开启，跨服天梯前256名玩家将自动参与比赛。拥有参赛资格的人数需大于等于64人，否则本次周冠军赛无法开启。\n参与比赛或竞猜玩法可获丰厚奖励，还有神器皮肤（死神镰刀）等你来拿。可别错过哦"), []), conds = [{minlev, arena_cluster_champion_data:get_const(guess_lev_limit)}]},
    cluster_dynamic_group:group_cast(?cluster_group_type_normal, mail, global_send, [GMail]).

%% @doc 排名奖励
rank_reward(Rank, MaxNum) when Rank =< MaxNum ->
    case arena_cluster_champion_data:rank_reward(Rank) of
        Items = [_ | _] ->
            case arena_cluster_champion_lib:rank_role(Rank) of
                {ok,#arena_champion_role{id = {_, ?arena_cluster_champion_robot_srvid}}} -> pass;
                {ok,#arena_champion_role{id = RoleId = {_, Sid}}} ->
%%                    var:update_role_var_list(RoleId, other, [{min, ?var_role_var_arena_cluster_champion_best_rank, Rank}]),
                    catch cluster_lib:cast(Sid, var, update_role_var_list, [RoleId, other, [{min, ?var_role_var_arena_cluster_champion_best_rank, Rank}]]),
                    catch cluster_lib:cast(Sid, room_feat_mgr, info, [{arena_cluster_champion_do_feat, RoleId, Rank}]),
                    catch cluster_lib:cast(Sid, role_weekly_mgr, info, [{cluster_champion_rank, RoleId, Rank}]),
                    case Rank > 0 andalso Rank =< arena_cluster_champion_data:get_const(hallowskin_reward_rank) of
                        true ->
                            EndTime = date:unixtime() + ?day_s(7),  %% 持续七天到下一次结算期，可能每个人会有几秒钟偏差
                            catch cluster_lib:cast(Sid, ?MODULE, info, [{sync_local_hallows_look, RoleId, Rank, EndTime}]),
                            ?INFO("~w领取了跨服冠军赛~w名的幻化皮肤", [RoleId, Rank]),
                            ok;
                        _ ->
                            skip
                    end,
                    mail:send(RoleId, {?T("周冠军赛赛季奖励"), color:msg(?T("亲爱的冒险者大人：\n \n恭喜您在本次周冠军赛中取得~ts名的成绩。以下是您的排名奖励。\n注：前三名神器皮肤奖励——“死神镰刀”已自动激活（限时7天），可前往“神器-幻化”界面直接使用"), [{binary,Rank}]), items, Items, ?mail_remark_arena});
                _ -> pass
            end;
        _ -> pass
    end,
    rank_reward(Rank + 1, MaxNum);
rank_reward(_Rank, _MaxNum) -> pass.

%% @doc 保存冠军赛结果信息
save_result(Rank, MaxNum) when Rank =< MaxNum ->
    case arena_cluster_champion_lib:rank_role(Rank) of
        {ok,#arena_champion_role{id = {_, ?arena_cluster_champion_robot_srvid}}} -> pass;
        {ok,#arena_champion_role{id = RoleId, combat_num = CNum, win = Win}} ->
            d_ets_lib:save_d_ets(arena_cluster_champion_result, #champion_result{id = RoleId, rank = Rank, cnum = CNum, win = Win});
        _ -> pass 
    end,
    save_result(Rank + 1, MaxNum);
save_result(_Rank, _MaxNum) -> pass.

%% 竞猜邮件发放
mail_bet() ->
    [do_mail_bet(I) || I <- ets:tab2list(arena_cluster_champion_bet)].
do_mail_bet(#champion_bet{id = RoleId, bet = Bet}) when Bet > 0 ->
    Items = [{?assets_cluster_guess_cent, Bet}],
    mail:send(RoleId, {?T("周冠军赛冠军币领取"), ?T("亲爱的冒险者大人：\n这是根据您在本次周冠军赛竞猜中获得的高级竞猜币转化成的冠军币。可使用冠军币在“冠军商店”中兑换珍稀道具。"), items, Items, ?mail_remark_arena}),
    ets:update_element(arena_cluster_champion_bet, RoleId, {#champion_bet.bet, 0});
do_mail_bet(_) ->
    ok.

%% 公告处理
%%notice_msg(idle, #{}) ->
%%    notice:broadcast(rumor, color:msg(?T("本次<div fontcolor=#d95014>周冠军赛将于12:00开启，参与比赛或竞猜玩法可获丰厚奖励哦"), []));
%%notice_msg(score_notice, #{num := 0}) ->
%%    notice:broadcast(rumor, color:msg(?T("新一轮<div fontcolor=#d95014>周冠军赛将于今晚21：05开启</div>。排位赛的前128名玩家将参加比赛，谁将登上冠军宝座，让我们拭目以待。"), []));
%%notice_msg(score_notice, #{num := 1}) ->
%%    notice:broadcast(rumor, color:msg(?T("新一轮<div fontcolor=#d95014>周冠军赛将于今晚21：05开启</div>。参与竞猜玩法可获竞猜积分，可用竞猜积分在积分商城处兑换稀有道具。"), []));
%%notice_msg(score_notice, #{num := 2}) ->
%%    notice:broadcast(rumor, color:msg(?T("本次周冠军赛即将开始，可<div fontcolor=#d95014>参加比赛和竞猜玩法</div>，大量奖励等你来拿！！"), []));
notice_msg(score_notice, _Arg) ->
    notice:broadcast(rumor, color:msg(?T("本次<div fontcolor=#d95014>周冠军赛将于12:00开启，参与比赛或竞猜玩法可获丰厚奖励哦"), []));

notice_msg(score_start, _Arg) ->
    notice:broadcast(rumor_left_top, color:msg(?T("本次周冠军赛正式开始！参与比赛或竞猜玩法可获丰厚奖励哦。~ts"), [{href, {?click_type_cluster_champion, green, [], ?T("前往参与")}}]));
notice_msg(champion_start, _Arg) ->
    notice:broadcast(rumor_left_top, color:msg(?T("周冠军赛选拔赛已结束，64强选手已经产生，真正的角逐即将开始！~ts"), [{href, {?click_type_cluster_champion, green, [], ?T("前往参与")}}]));
notice_msg(champion_4_start, _Arg) ->
    notice:broadcast(rumor_left_top, color:msg(?T("周冠军赛8强选手已经产生，谁将在跨服时空中夺得冠军宝座，让我们拭目以待！~ts"), [{href, {?click_type_cluster_champion, green, [], ?T("前往参与")}}]));
notice_msg(champion_round_start, #champion_state{step = ?arena_cluster_champion_step_8, round = 2}) ->
    notice:broadcast(rumor_left_top, color:msg(?T("周冠军赛4强选手已经诞生！他们分别是~ts，谁能成为冠军，让我们拭目以待！~ts  "), [{list, [{name,Rid,Name}||#arena_champion_role{id =Rid,name=Name}<-arena_cluster_champion_lib:list_rank(4)]}, {href, {?click_type_cluster_champion, green, [], ?T("前往参与")}}]));
notice_msg(champion_round_start, #champion_state{step = ?arena_cluster_champion_step_8, round = 3}) ->
    notice:broadcast(rumor_left_top, color:msg(?T("~ts即将进行周冠军赛的最后对决！谁将成为冠军，让我们拭目以待！~ts  "), [{list, [{name,Rid,Name}||#arena_champion_role{id =Rid,name=Name}<-arena_cluster_champion_lib:list_rank(2)]}, {href, {?click_type_cluster_champion, green, [], ?T("前往参与")}}]));
notice_msg(champion_end, _Arg) ->
    [#arena_champion_role{id = Rid = {_, Sid}, name=Name}|_] = arena_cluster_champion_lib:list_rank(1),
    SRId = case Sid of
               <<"robot">> -> sys_lib:srv_id();
               <<>> -> sys_lib:srv_id();
               _ -> Sid
           end,
    Msg1 = color:format({string, {red, util:fbin(?T("S~w"), [game_lib:get_sid(SRId)])}}),
    notice:broadcast(rumor_left_top, color:msg(?T("恭喜来自~ts的~ts获得本次周冠军赛第一名！比赛和竞猜奖励已通过邮件发放，请各位冒险者大大注意查收"), [Msg1, {name,Rid,Name}]));
notice_msg(_Label, _Arg) ->
    ok.

is_open() ->
    case ets:lookup(arena_cluster_champion_ext, arena_champion_merge_status) of
        [{_, true}] -> true;
        _ -> cluster_dynamic_group:is_main(?cluster_group_type_normal)
    end.

%% 初始化合服状态
init_merge() ->
    MergeIndex = sys_env:get(merge_index, 0),
    NowIndex = case ets:lookup(arena_cluster_champion_ext, arena_champion_merge_index) of
                   [{_, IndexT}] -> IndexT;
                   _ -> 0
               end,
    case MergeIndex =/= NowIndex of
        true -> %% 进行了合服操作，周冠军赛暂时转换为本服模式
            ?INFO("跨服竞技场变换为合服状态"),
            d_ets_lib:save_d_ets(arena_cluster_champion_ext, {arena_champion_merge_index, MergeIndex}),
            d_ets_lib:save_d_ets(arena_cluster_champion_ext, {arena_champion_merge_status, true});
        _ ->
            skip
    end,
    ok.

get_merge_status() ->
    case ets:lookup(arena_cluster_champion_ext, arena_champion_merge_status) of
       [{_, true}] -> true;
       _ -> false
   end.
