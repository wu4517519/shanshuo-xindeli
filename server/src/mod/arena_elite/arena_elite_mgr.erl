%%----------------------------------------------------
%% 精英赛游戏服管理进程
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(arena_elite_mgr).
-behaviour(gen_fsm).
-export([
    m/0
    ,info/1
    ,cast/1
    ,call/1
    ,start_link/0
]).
-export([
    check_open/0
    ,get_ranks/1
    ,get_ranks/0
    ,check_is_king/1
    ,get_role_ranks/1
    ,get_role_ranks/2
    ,get_zid/1
    ,get_zone_info/0
]).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, open/2]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,switch = open
         }).
-include("common.hrl").
-include("role.hrl").
-include("arena_elite.hrl").
-include_lib("stdlib/include/ms_transform.hrl").

%% @doc 获取本服战区id
-spec get_zid(role_id()) -> integer().
get_zid({_, Sid}) ->
    get_zid(Sid);
get_zid(Sid) ->
    case Sid == sys_lib:srv_id() of
        true ->
            get_srv_zid();
        _ ->
            case catch big_world_lib:call(all_big_world, c_arena_elite_lib, get_srv_zone_id, [Sid]) of
                ZoneId when is_integer(ZoneId) -> ZoneId;
                _ ->
                    get_srv_zid()
            end
    end.
get_srv_zid() ->
    case catch ets:lookup(arena_elite_other, arena_elite_zone_id) of
        [{_, ZoneId}|_] ->
            ZoneId;
        _ ->
            [_, Zid] = string_util:explode(sys_lib:srv_id(), "_"),
            (list_to_integer(Zid) - 1) div 200 + 1
    end.

get_max_zone_info() ->
    case catch ets:lookup(arena_elite_other, arena_elite_max_zone_info) of
        [{_, ZoneInfo}|_] ->
            ZoneInfo;
        _ -> []
    end.

%% @doc 判断本服精英赛是否已开启
-spec check_open() -> {false, binary()} | {ok, atom, pos_integer(), pos_integer(), pos_integer()}.
check_open() ->
    WorldLev = world_lev:get_world_lev(),
    LimitWorldLev =arena_elite_data:get_constant(open_world_lev_limit),
    case sys_env:get(arena_elite_state) of
        {StateName, Ts, TimeOut, Period} ->
            case WorldLev >= LimitWorldLev of
                true ->
                    {ok, StateName, Ts, TimeOut, Period};
                _ ->
                    {false, util:fbin(?T("世界等级~w级开启超凡段位赛"), [LimitWorldLev])}
            end;
        _ ->
            {false, ?T("超凡段位赛未开启")}
    end.

%% @doc 判断玩家是否获得王者赛资格
check_is_king(#role_robot{id = Id}) ->
    check_is_king(Id);
check_is_king(#role{id = Id, m_arena_elite = #m_arena_elite{lev = Lev}}) ->
    case check_open() of
        {ok, second_king, _Ts, _TimeOut, _Period} ->
            LimitLev = arena_elite_data:get_constant(king_match_condition),
            case Lev >= LimitLev of
                true -> true;
                _ ->
                    case ets:lookup(arena_elite_role, Id) of
                        [#c_e_role{is_king = ?true} | _] ->
                            true;
                        _ ->
                            false
                    end
            end;
        _ ->
            false
    end;
check_is_king(Id) ->
    case check_open() of
        {ok, second_king, _Ts, _TimeOut, _Period} ->
            case ets:lookup(arena_elite_role, Id) of
                [#c_e_role{is_king = ?true} | _] ->
                    true;
                _ ->
                    false
            end;
        _ ->
            false
    end.

%% @doc 请求当前赛季排行榜数据
-spec get_role_ranks(pos_integer()) -> pos_integer().
get_role_ranks(Id) ->
    case ets:match_object(arena_elite_rank, #arena_elite_rank{id = Id, _ = '_'}) of
        [#arena_elite_rank{rank = Rank}|_] ->
            Rank;
        _ -> 0
    end.
get_role_ranks(Id, ZoneId) ->
    case ZoneId == get_srv_zid() of
        true ->
            get_role_ranks(Id);
        _ ->
            case catch big_world_lib:call(all_big_world, c_arena_elite_lib, get_role_ranks, [Id, ZoneId]) of
                Rank when is_integer(Rank) -> Rank;
                _ -> 0
            end
    end.

%% @doc 请求当前赛季排行榜数据
-spec get_ranks() -> {false, binary()} | {ok, atom, pos_integer(), pos_integer(), pos_integer()}.
get_ranks() ->
    L =  ets:tab2list(arena_elite_rank),
    L.

%% @doc 请求历史赛季排行榜数据
-spec get_ranks(pos_integer()) -> {false, binary()} | {ok, atom, pos_integer(), pos_integer(), pos_integer()}.
get_ranks(Key) ->
    case ets:lookup(arena_old_elite_rank, Key) of
        [{Key, L}|_] ->
            [{ZoneId, [arena_elite_ver:do_rank_ver(Rank) || Rank <- Data]} || {ZoneId, Data} <- L];
%%            L;
        _ ->
            ?ERR("中央服信息不同步，找不到历史赛季数据:~w", [Key]),
            info({sync_old_rank_data, Key}),
            []
    end.

%% @doc 请求历史赛季战区数据
-spec get_zone_info() -> {false, binary()} | {ok, atom, pos_integer(), pos_integer(), pos_integer()}.
get_zone_info() ->
    get_max_zone_info().
%%    List = ets:tab2list(arena_old_elite_rank),
%%    Fun = fun({Period, L}, Acc) ->
%%        case [ZoneId || {ZoneId, _} <- L, is_integer(ZoneId)] of
%%            [] ->
%%                [{Period, 1} | Acc];
%%            L2 ->
%%                [{Period, lists:max(L2)} | Acc]
%%        end
%%    end,
%%    OldPeriodInfo = lists:foldl(Fun, [], List),
%%    case sys_env:get(arena_elite_state) of
%%        {_StateName, _Ts, _TimeOut, Period} ->
%%            MaxZoneId = get_max_zid(),
%%            [{Period, MaxZoneId} | OldPeriodInfo];
%%        _ -> OldPeriodInfo
%%    end.

%% 更新ets/dets信息
update_ets(Tab, Data, reset_all) ->
    ets:delete_all_objects(Tab),
    dets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, reset_ets) ->
    ets:delete_all_objects(Tab),
    update_ets(Tab, Data, ets);
update_ets(Tab, Data, all) ->
    update_ets(Tab, Data, ets),
    update_ets(Tab, Data, dets);
update_ets(Tab, Data, ets) ->
    ets:insert(Tab, Data);
update_ets(Tab, Data, dets) ->
    dets:insert(Tab, Data).

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    gen_fsm:send_event(?MODULE, timeout).

%% @doc INFO信息请求
info(Info) ->
    ?MODULE ! Info.

%% @doc cast异步请求
cast(Event) ->
    gen_fsm:send_all_state_event(?MODULE, Event).

%% @doc call同步请求
call(Event) ->
    ?GFCALL(?MODULE, Event).

start_link()->
    gen_fsm:start_link({local, ?MODULE}, ?MODULE, [], []).

init([])->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),

    %% 精英赛神器、头像框奖励处理 之前的逻辑合服换区会出现问题
    dets:open_file(arena_elite_hallows_award, [{file, "./dets/arena_elite_hallows_award.dets"}, {keypos, 1}, {type, set}]),
    ets:new(arena_elite_hallows_award, [set, named_table, public, {keypos, 1}]),
    ets:from_dets(arena_elite_hallows_award, arena_elite_hallows_award),

    %% 精英赛数据信息
    dets:open_file(arena_elite_role, [{file, "./dets/arena_elite_role.dets"}, {keypos, #c_e_role.id}, {type, set}]),
    ets:new(arena_elite_role, [set, named_table, public, {keypos, #c_e_role.id}]),
    %% 精英赛当前赛季排行榜
    dets:open_file(arena_elite_rank, [{file, "./dets/arena_elite_rank.dets"}, {keypos, #arena_elite_rank.rank}, {type, set}]),
    ets:new(arena_elite_rank, [set, named_table, public, {keypos, #arena_elite_rank.rank}]),
    %% 精英赛历史赛季排行榜
    dets:open_file(arena_old_elite_rank, [{file, "./dets/arena_old_elite_rank.dets"}, {keypos, 1}, {type, set}]),
    ets:new(arena_old_elite_rank, [set, named_table, public, {keypos, 1}]),
    %% 杂项
    dets:open_file(arena_elite_other, [{file, "./dets/arena_elite_other.dets"}, {keypos, 1}, {type, set}]),
    ets:new(arena_elite_other, [set, named_table, public, {keypos, 1}]),

    %% 镜像数据
    dets:open_file(arena_elite_mirror, [{file, "./dets/arena_elite_mirror.dets"}, {keypos, #arena_elite_role.id}, {type, set}]),
    ets:new(arena_elite_mirror, [set, named_table, public, {keypos, #arena_elite_role.id}]),

    %% 记录结算时玩家段位{id, elite_lev, score}
    dets:open_file(arena_elite_reward_lev, [{file, "./dets/arena_elite_reward_lev.dets"}, {keypos, 1}, {type, set}]),
    ets:new(arena_elite_reward_lev, [set, named_table, public, {keypos, 1}]),

    Fun2 =
        fun(Data) ->
            NewData = c_arena_elite_mgr:do_ver(Data),
            update_ets(arena_elite_role, NewData, all),
            continue
        end,
    dets:traverse(arena_elite_role, Fun2),

%%    ets:from_dets(arena_elite_role, arena_elite_role),
    ets:from_dets(arena_elite_rank, arena_elite_rank),
    ets:from_dets(arena_old_elite_rank, arena_old_elite_rank),
    ets:from_dets(arena_elite_other, arena_elite_other),
    ets:from_dets(arena_elite_reward_lev, arena_elite_reward_lev),

    Fun3 =
        fun(Data) ->
            NewData = arena_elite_mirror:do_ver(Data),
            update_ets(arena_elite_mirror, NewData, all),
            continue
        end,
    dets:traverse(arena_elite_mirror, Fun3),
    ets:from_dets(arena_elite_mirror, arena_elite_mirror),

    Ms = date:unixtime(ms),
    {Ts, TimeOut, Switch} =
        case sys_env:get(arena_elite_open_state) of
            {TsT, TimeOutT, StateT} ->
                {TsT, TimeOutT, StateT};
            _ ->
                NextOpenTime = arena_elite_data:get_constant(open_time),
                TimeOutT = date:next_diff(NextOpenTime) * 1000,
                {Ms, TimeOutT, idle}
        end,
    sys_env:save(arena_elite_open_state, {Ts, TimeOut, Switch}),
    State = #state{ts = Ts, timeout = TimeOut, switch = Switch},
    put(sync_rank_data_timer, erlang:send_after(300000 + util:rand(1, 60000), self(), sync_rank_data)),

    arena_elite_match_mgr:do_open_match_pro(),

    %% 上传战区分组所需信息
    put(arena_elite_update_zone_info, erlang:send_after(180 * 1000 + util:rand(1, 360000), self(), update_zone_info)),

    ?INFO("启动完成"),
    {ok, Switch, State, max(1, Ts + TimeOut - Ms)}.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

%% 上传战区数据
handle_info(update_zone_info, StateName, State) ->
    SrvId = sys_lib:srv_id(),
    MergeSrvs = sys_lib:srv_full_id(),
    Num = get_arena_elite_num(),
    WorldLev = world_lev:get_world_lev(),
    OPenTime = sys_env:get(open_timestamp),
    ?INFO("===同步游戏服活跃人数~w", [{SrvId, Num, WorldLev, OPenTime, MergeSrvs}]),
    big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_join_role, {SrvId, Num, WorldLev, OPenTime, MergeSrvs}}]),
    case erase(arena_elite_update_zone_info) of
        undefined -> ok;
        Timer -> catch erlang:cancel_timer(Timer)
    end,
    put(arena_elite_update_zone_info, erlang:send_after(date:next_diff({4,0,0}) * 1000 + util:rand(1, 3600000), self(), update_zone_info)),
    continue(StateName, State);

%% 9377战区重置后 会发这个消息过来，要处理重新请求战区数据
handle_info(do_9377_update_zone_id, StateName, State) ->
    ?INFO("9377收到战区手动重置信息"),
    big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_join_role, sys_lib:srv_id(), self()}]),
    continue(StateName, State);

%% 创建ets
handle_info(gm_open_ets, StateName, State) ->
    %% 精英赛神器、头像框奖励处理 之前的逻辑合服换区会出现问题
    case ets:info(arena_elite_hallows_award, size) of
        undefined ->
            dets:open_file(arena_elite_hallows_award, [{file, "./dets/arena_elite_hallows_award.dets"}, {keypos, 1}, {type, set}]),
            ets:new(arena_elite_hallows_award, [set, named_table, public, {keypos, 1}]);
        _ -> skip
    end,
    info(gm_hallows_award_to_ets),
    ?INFO("执行了精英赛头像框修复代码"),
    continue(StateName, State);

%% 将hallows_award数据转移到arena_elite_hallows_award中，不删除
handle_info(gm_hallows_award_to_ets, StateName, State) ->
    %% 精英赛神器、头像框奖励处理 之前的逻辑合服换区会出现问题
    case ets:lookup(arena_elite_other, hallows_award) of
        [{_, Ranks, _EndTimeT}] ->
            [cluster_lib:cast(Sid, ?MODULE, info, [{save_hallows_award_to_ets, {IdT, Rank, ELev, Score}}]) || {IdT = {_, Sid}, Rank, ELev, Score} <- Ranks];
        _ ->
            ?ERR("精英赛数据转移出错:~w", [ets:lookup(arena_elite_other, hallows_award)]),
            skip
    end,
    ?INFO("执行了精英赛头像框修复数据转移代码"),
    continue(StateName, State);
%% 保存收到的角色结算排行信息
handle_info({save_hallows_award_to_ets, {IdT, Rank, ELev, Score}}, StateName, State) ->
    ?INFO("精英赛头像框排行数据:~w", [{IdT, Rank, ELev, Score}]),
    ets:insert(arena_elite_hallows_award, {IdT, Rank, ELev, Score}),
    dets:insert(arena_elite_hallows_award, {IdT, Rank, ELev, Score}),
    continue(StateName, State);

%% 中央服同步新战区数据
handle_info({update_zone_id, Period, ZoneId, MaxZoneId}, StateName, State) ->
    ?INFO("===精英赛同步战区~w", [ZoneId]),
    update_ets(arena_elite_other, {arena_elite_zone_id, ZoneId}, all),
    L = get_max_zone_info(),
    NewL = lists:keystore(Period, 1, L, {Period, MaxZoneId}),
    update_ets(arena_elite_other, {arena_elite_max_zone_info, NewL}, all),
    continue(StateName, State);

%% 中央服同步新战区数据
handle_info({update_max_zone_id, Period, MaxZoneId}, StateName, State) ->
    ?INFO("===精英赛同步最大战区~w", [MaxZoneId]),
    L = get_max_zone_info(),
    NewL = lists:keystore(Period, 1, L, {Period, MaxZoneId}),
    update_ets(arena_elite_other, {arena_elite_max_zone_info, NewL}, all),
    continue(StateName, State);

%% 中央服同步新战区数据
handle_info({update_max_zone_info, ZoneInfo}, StateName, State) ->
    ?INFO("===精英赛同步最大战区~w", [ZoneInfo]),
    update_ets(arena_elite_other, {arena_elite_max_zone_info, ZoneInfo}, all),
    continue(StateName, State);

%% 刷新玩家数据
handle_info({update_arena_role, PushRole = #c_e_role{id = Id, elite_lev = Lev, score = Score, match_power = MatchPower, is_king = IsKing}}, StateName, State) ->
    update_ets(arena_elite_role, PushRole, all),
    cluster_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role, PushRole}]),
    case big_world_lib:center_node() == cluster_lib:center_node() of
        true ->
            skip;
        _ ->
            case big_world_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role, PushRole}]) of
                {error, not_ready} ->
                    big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_arena_role_not_ver, {Id, Lev, Score, IsKing}}]);
                _ ->
                    ok
            end
    end,
    continue(StateName, State);

%% 新赛季慢慢上传玩家数据
handle_info(new_period_update_arena_role, StateName, State) ->
    case get(arena_elite_king_roles) of
        [PushRole = #c_e_role{id = Id, elite_lev = Lev, score = Score, is_king = IsKing} | Others] ->
            cluster_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role2, PushRole}]),
            case big_world_lib:center_node() == cluster_lib:center_node() of
                true -> skip;
                _ ->
                    case big_world_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role2, PushRole}]) of
                        {error, not_ready} ->
                            big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_arena_role_not_ver2, {Id, Lev, Score, IsKing}}]);
                        _ -> ok
                    end
            end,
            put(arena_elite_king_roles, Others),
            erlang:send_after(util:rand(100, 200), self(), new_period_update_arena_role);
        _ -> ok
    end,
    continue(StateName, State);

%% 新赛季慢慢上传玩家数据
handle_info({new_period_update_arena_role, PushRole}, StateName, State) ->
    update_ets(arena_elite_role, PushRole, all),
    erlang:send_after(util:rand(1, 180), self(), {sync_update_arena_role, PushRole}),
    continue(StateName, State);

%% 赛季2bug处理:
%% 赛季1结算时大世界服未重置段位，这里统计赛季2未登陆的玩家id，大世界服会进行重置操作
%% 只是修改匹配池数据
handle_info(gm_calc_no_login_id, StateName, State) ->
    Ids = load_no_login(),
    cluster_lib:cast(center, c_arena_elite_mgr, info, [{gm_calc_no_login_id, Ids}]),
    case big_world_lib:center_node() == cluster_lib:center_node() of
        true ->
            skip;
        _ ->
            big_world_lib:cast(center, c_arena_elite_mgr, info, [{gm_calc_no_login_id, Ids}])
    end,
    continue(StateName, State);

%% 上传玩家机器人数据
handle_info(sync_status_to_zone_update_robot, StateName, State) ->
%%    update_ets(arena_elite_role, all),
    LimitWorldLev = arena_elite_data:get_constant(open_world_lev_limit),
    WorldLev = world_lev:get_world_lev(),
    case LimitWorldLev < WorldLev of
        true ->
            put(sync_status_to_zone_update_robot, load()),
            erlang:send_after(util:rand(1, 180), self(), sync_update_arena_role_robot);
        _ -> ok
    end,
    continue(StateName, State);
%% 上传玩家机器人数据
handle_info(sync_update_arena_role_robot, StateName, State) ->
    case get(sync_status_to_zone_update_robot) of
        [PushRole = #c_e_role{id = Id}|L] ->
            case ets:lookup(arena_elite_role, Id) of
                [_|_] -> ok;
                _ -> update_ets(arena_elite_role, PushRole, all)
            end,
            cluster_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role_robot, PushRole}]),
            case big_world_lib:center_node() == cluster_lib:center_node() of
                true ->
                    skip;
                _ ->
                    big_world_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role_robot, PushRole}])
            end,
            put(sync_status_to_zone_update_robot, L),
            erlang:send_after(util:rand(100, 280), self(), sync_update_arena_role_robot);
        _ ->
            ok
    end,
    continue(StateName, State);

%% 刷新中央服玩家数据
handle_info({sync_update_arena_role, PushRole = #c_e_role{id = Id, elite_lev = Lev, score = Score, is_king = IsKing}}, StateName, State) ->
    cluster_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role2, PushRole}]),
    case big_world_lib:center_node() == cluster_lib:center_node() of
        true ->
            skip;
        _ ->
            case big_world_lib:cast(center, c_arena_elite_mgr, info, [{update_arena_role2, PushRole}]) of
                {error, not_ready} ->
                    big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_arena_role_not_ver2, {Id, Lev, Score, IsKing}}]);
                _ ->
                    ok
            end
    end,
    continue(StateName, State);

%% 连接中央服成功 请求中央服赛季数据
handle_info(sync_data, StateName, State) ->
    cluster_lib:cast(center, c_arena_elite_mgr, info, [{sync_data, self()}]),
    continue(StateName, State);

%% 请求同步历史赛季数据(预防中央服数据不同步的兼容方法)
handle_info({sync_old_rank_data, Key}, StateName, State) ->
    big_world_lib:cast(center, c_arena_elite_mgr, info, [{sync_old_rank_data, Key, self()}]),
    continue(StateName, State);
%% 同步历史赛季数据(预防中央服数据不同步的兼容方法)
handle_info({sync_old_rank_data_to_zone, Period, L}, StateName, State) ->
    update_ets(arena_old_elite_rank, {Period, L}, all),
    continue(StateName, State);

%% 定时请求当前赛季排行数据
handle_info(sync_rank_data, StateName, State) ->
    big_world_lib:cast(center, c_arena_elite_mgr, info, [{sync_rank_data, self(), sys_lib:srv_id()}]),
    case get(sync_rank_data_timer) of
        undefined -> ok;
        Timer -> erlang:cancel_timer(Timer)
    end,
    put(sync_rank_data_timer, erlang:send_after(300000 + util:rand(1, 60000), self(), sync_rank_data)),
    continue(StateName, State);
%% 同步当前赛季排行数据
handle_info({sync_rank_data, L}, StateName, State) ->
    update_ets(arena_elite_rank, L, reset_ets),
    put(arena_elite_rank, L),
    continue(StateName, State);

%% 收到中央服状态变化信息 同步新赛季上半赛季开战状态
handle_info({sync_status_to_zone_clean, StateName, Ts, TimeOut, Period, StartTime}, StateName2, State) ->
    sys_env:save(arena_elite_state_start_time, StartTime),
    sys_env:save(arena_elite_state, {StateName, Ts, TimeOut, Period}),
    do_award(del),

    ets:delete_all_objects(arena_elite_role),
    dets:delete_all_objects(arena_elite_role),

    ets:delete_all_objects(arena_elite_rank),
    dets:delete_all_objects(arena_elite_rank),

    ets:delete_all_objects(arena_old_elite_rank),
    dets:delete_all_objects(arena_old_elite_rank),

    ets:delete_all_objects(arena_elite_other),
    dets:delete_all_objects(arena_elite_other),

    ets:delete_all_objects(role_arena_elite_log),
    dets:delete_all_objects(role_arena_elite_log),

    ets:delete_all_objects(arena_elite_mirror),
    dets:delete_all_objects(arena_elite_mirror),

    ets:delete_all_objects(arena_elite_reward_lev),
    dets:delete_all_objects(arena_elite_reward_lev),

    role_group:apply(world, {arena_elite_lib, get_info, []}),
    continue(StateName2, State);

handle_info({sync_status_to_zone, idle, Ts, TimeOut, Period, StartTime}, StateName2, State) ->
    sys_env:save(arena_elite_state_start_time, StartTime),
    sys_env:save(arena_elite_state, {idle, Ts, TimeOut, Period}),
    continue(StateName2, State);
handle_info({sync_status_to_zone, first_routine, Ts, TimeOut, Period, StartTime}, StateName, State) ->
    ?INFO("同步上半赛季开启阶段,", []),
    case check_open() of
        {ok, first_routine, _, _, Period} ->
            sys_env:save(arena_elite_state, {first_routine, Ts, TimeOut, Period}),
            role_group:apply(world, {arena_elite_lib, get_info, []}),
            ok;
        {ok, _, _, _, OldPeriod} ->
            sys_env:save(arena_elite_state, {first_routine, Ts, TimeOut, Period}),
            L = ets:tab2list(arena_elite_rank),
            Ranks = [{IdT, Rank, ELev, Score} || #arena_elite_rank{rank = Rank, id = IdT, elite_lev = ELev, score = Score} <- L, Rank<101 andalso Rank>0],
            update_ets(arena_elite_other, {hallows_award, Ranks, util:ceil((TimeOut + Ts)/1000)}, all),

            ets:delete_all_objects(arena_elite_hallows_award),
            dets:delete_all_objects(arena_elite_hallows_award),
            [cluster_lib:cast(Sid, ?MODULE, info, [{save_hallows_award_to_ets, {IdT, Rank, ELev, Score}}]) || {IdT = {_, Sid}, Rank, ELev, Score} <- Ranks],


            NoticeMsg = color:msg(?T("跨服PVP玩法超凡段位赛~ts已开启，击败各路豪强，酷炫强力的~ts和海量资源属于你！~ts"),
                [{string, {blue, util:fbin(?T("第~w赛季（上半赛季）"), [Period])}}, {string, {orange, ?T("神器幻化外观")}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg),

            %% 执行一次段位结算, 清空ets, 防止数据无上限累计，在玩家挑战的时候重新计算
%%            case Period == 1 of
%%                true -> ok;
%%                _ ->
%%                    erlang:send_after(util:rand(6000, 120000), self(), {sync_old_rank_data, max(1, Period - 1)}),
%%                    do_init_king_role(false),
%%                    do_award(del)
%%            end,
            erlang:send_after(util:rand(6000, 120000), self(), {sync_old_rank_data, max(1, Period - 1)}),
            do_init_king_role(false),
            do_award(del),

            role_group:apply(world, {hallows_look, arena_elite_activate, []}),
            role_group:apply(world, {arena_elite_lib, get_info, []}),
            room_feat_mgr:info({arena_elite_do_feat, OldPeriod, Ranks}),
            ok;
        _ ->
            ?INFO("本服未达到开启条件, 不广播", []),
            sys_env:save(arena_elite_state, {first_routine, Ts, TimeOut, Period}),
            skip
    end,
    big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_join_role, sys_lib:srv_id(), self()}]),
    sys_env:save(arena_elite_state_start_time, StartTime),
    continue(StateName, State);
handle_info({sync_status_to_zone, second_routine, Ts, TimeOut, Period, StartTime}, StateName, State) ->
    case check_open() of
        {ok, second_routine, _, _, _} ->
            ?INFO("同步下赛季半赛季开启阶段1", []),
            sys_env:save(arena_elite_state, {second_routine, Ts, TimeOut, Period}),
            ok;
        {ok, _, _, _, _} ->
            ?INFO("同步下半赛季开启阶段2", []),

            sys_env:save(arena_elite_state, {second_routine, Ts, TimeOut, Period}),

            %% 下半赛季开启执行一次结算
            do_award(none),

            role_group:apply(world, {arena_elite_lib, get_info, []}),

            NoticeMsg = color:msg(?T("跨服PVP玩法超凡段位赛~ts已开启，酷炫强力的~ts在召唤着强者！你会是下一位强者吗？~ts"),
                [{string, {blue, util:fbin(?T("第~w赛季（下半赛季）"), [Period])}}, {string, {orange, ?T("神器幻化外观")}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg),

            L = ets:tab2list(arena_elite_rank),
            Ranks = [{IdT, Rank, ELev, Score} || #arena_elite_rank{rank = Rank, id = IdT, elite_lev = ELev, score = Score} <- L, Rank<101 andalso Rank>0],
            update_ets(arena_elite_other, {hallows_award, Ranks, util:ceil((TimeOut + Ts)/1000 + ?day_s(arena_elite_data:get_constant(second_king)))}, all),

            ets:delete_all_objects(arena_elite_hallows_award),
            dets:delete_all_objects(arena_elite_hallows_award),
            [cluster_lib:cast(Sid, ?MODULE, info, [{save_hallows_award_to_ets, {IdT, Rank, ELev, Score}}]) || {IdT = {_, Sid}, Rank, ELev, Score} <- Ranks],

            role_group:apply(world, {hallows_look, arena_elite_activate, []}),

            ok;
        _ ->
            ?INFO("本服未达到超凡段位赛开启条件, 同步下半赛季阶段", []),
            sys_env:save(arena_elite_state, {second_routine, Ts, TimeOut, Period}),
            skip
    end,
    big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_join_role, sys_lib:srv_id(), self()}]),
    sys_env:save(arena_elite_state_start_time, StartTime),
    continue(StateName, State);
handle_info({sync_status_to_zone, second_king, Ts, TimeOut, Period, StartTime}, StateName, State) ->
    case check_open() of
        {ok, second_king, _, _, _} ->
            ?INFO("同步下赛季半赛季开启阶段1", []),
            sys_env:save(arena_elite_state, {second_king, Ts, TimeOut, Period}),
            ok;
        {ok, _, _, _, _} ->
            ?INFO("同步上半赛季开启阶段2", []),
            %% 锁定王者赛参战人员
            do_init_king_role(true),

            NoticeMsg = color:msg(?T("跨服PVP玩法超凡段位赛~ts已开启，达到“超凡王者”段位的勇者将进行角逐！王者赛的战斗奖励将比常规赛更丰厚，荣誉属于真正的强者！~ts"),
                [{string, {blue, ?T("王者赛")}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg),

            sys_env:save(arena_elite_state, {second_king, Ts, TimeOut, Period}),
            role_group:apply(world, {arena_elite_lib, get_info, []}),
            ok;
        _ ->
            ?INFO("本服未达到超凡段位赛开启条件, 同步王者赛匹配阶段", []),
            sys_env:save(arena_elite_state, {second_king, Ts, TimeOut, Period}),
            skip
    end,
    big_world_lib:cast(center_all, c_arena_elite_mgr, info, [{update_join_role, sys_lib:srv_id(), self()}]),
    sys_env:save(arena_elite_state_start_time, StartTime),
    continue(StateName, State);

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= open ->
    continue(StateName, State#state{switch = S});

handle_info(_Info, StateName, State) ->
    continue(StateName, State).

terminate(_Reason, _StateName, _State) ->
    ?INFO("开始关闭"),
    ets:to_dets(arena_elite_rank, arena_elite_rank),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {next_state, StateName, State, max(1, Ts + Timeout - Ms)}.
continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    Ms = date:unixtime(ms),
    {reply, Reply, StateName, State, max(1, Ts + Timeout - Ms)}.

%% 空闲
idle(timeout, State) ->
    ?INFO("精英赛开战, 进入开战期", []),
    Ts = date:unixtime(ms),
%%    OpenTime = arena_elite_data:get_constant(open_times),
%%    TimeOut = OpenTime * 1000,

    NextOpenTime = arena_elite_data:get_constant(close_time),
    TimeOut = date:next_diff(NextOpenTime) * 1000,

    sys_env:save(arena_elite_open_state, {Ts, TimeOut, open}),
    role_group:apply(world, {arena_elite_lib, push_combat_state, []}),
    case check_open() of
        {false, _Msg} ->
            skip;
        _ ->
            NoticeMsg = color:msg(?T("跨服PVP玩法超凡段位赛已开启挑战，请勇者们前来参与，酷炫强力的~ts在召唤着你！荣誉属于真正的强者！~ts"),
                [{string, {orange, ?T("神器幻化外观")}}, {href, {?click_type_arena_elite, green, [], ?T("【我要参与】")}}]),
            notice:broadcast(rumor_left_top, NoticeMsg)
    end,

    continue(open, State#state{ts = Ts, timeout = TimeOut, switch = open});
idle(_Any, State) ->
    continue(idle, State).

%% 开战中
open(timeout, State = #state{}) ->
    ?INFO("精英赛开战时间结束, 进入空闲期", []),
    Ts = date:unixtime(ms),
    NextOpenTime = arena_elite_data:get_constant(open_time),
    TimeOut = date:next_diff(NextOpenTime) * 1000,
    sys_env:save(arena_elite_open_state, {Ts, TimeOut, idle}),
    role_group:apply(world, {arena_elite_lib, push_combat_state, []}),
%%    notice:broadcast(rumor_left_top, ?T("精英赛已进入休战期！")),
    continue(idle, State#state{ts = Ts, timeout = TimeOut, switch = idle});
open(_Any, State) ->
    continue(open, State).

%%--------------------------------------------
%% 内部方法
%%--------------------------------------------
% 锁定王者赛参赛人员
do_init_king_role(Flag) ->
    ZoneId = get_zid(sys_lib:srv_id()),
    Fun = fun(CRole = #c_e_role{elite_lev = EliteLev, is_king = IsKing}, Acc) ->
        case Flag of
            false when IsKing == ?true ->
                NewCRole = CRole#c_e_role{is_king = ?false, zid = ZoneId},
                update_ets(arena_elite_role, NewCRole, all),
                [NewCRole | Acc];
            true when EliteLev >= 18 ->
                NewCRole = CRole#c_e_role{is_king = ?true, zid = ZoneId},
                update_ets(arena_elite_role, NewCRole, all),
                [NewCRole | Acc];
            _ -> Acc
        end
    end,
    L = ets:foldl(Fun, [], arena_elite_role),
    put(arena_elite_king_roles, L),
    erlang:send_after(util:rand(1, 200), self(), new_period_update_arena_role).

get_content(Lev, Msg1, Msg2) when Lev >= 22 ->
    Msg3 = {string, {orange, ?T("【海神三叉戟】")}},
    Msg4 = {string, {orange, ?T("【冠世王者】")}},
    color:msg(?T("尊敬的冒险者大人，恭喜您在~ts中获得~ts的段位！除了以下的段位结算奖励，还有~ts神器幻化外观和~ts头像框，希望您在接下来的赛季中能继续出色的表现！"),
        [Msg1, Msg2, Msg3, Msg4]);
get_content(Lev, Msg1, Msg2) when Lev >= 20 ->
    Msg3 = {string, {orange, ?T("【冠世王者】")}},
    color:msg(?T("尊敬的冒险者大人，恭喜您在~ts中获得~ts的段位！除了以下的段位结算奖励，还有~ts头像框，希望您在接下来的赛季中能继续出色的表现！"),
        [Msg1, Msg2, Msg3]);
get_content(_, Msg1, Msg2) ->
    color:msg(?T("尊敬的冒险者大人，恭喜您在~ts中获得~ts的段位！以下是段位结算奖励，希望您在接下来的赛季中能继续出色的表现！"), [Msg1, Msg2]).

% 执行一次段位结算
do_award(Type) ->
    Fun = fun(#c_e_role{id = Id, lev = RoleLev, elite_lev = Lev, score = Score}, Acc) ->
        case RoleLev >= arena_elite_data:get_constant(open_person_lev_limit) of
            true ->
                case arena_elite_data:get_award(Lev) of
                    Rewards  = [_|_] ->
                        Name = arena_elite_data:get_lev_name(Lev),
                        Msg1 = case Type of
                                   del -> {string, {blue, ?T("超凡段位赛（下半赛季）")}};
                                   _ -> {string, {blue, ?T("超凡段位赛（上半赛季）")}}
                               end,
                        Msg2 = {string, {blue, util:fbin(?T("【~ts】"), [Name])}},
                        Content = get_content(Lev, Msg1, Msg2),
                        {Assets, Items} = format:split_assets_items(Rewards),
                        LogMsg = util:fbin("超凡段位赛段位等级结算奖励[elite_lev:~w]", [Lev]),
                        Mail = {?T("超凡段位赛结算奖励"), Content, Assets, Items, LogMsg},
                        mail:send(Id, Mail),
                        [{Id, Lev, Score}|Acc];
                    _ ->
                        Acc
                end;
            _ ->
                Acc
        end
    end,
    L = ets:foldl(Fun, [], arena_elite_role),
    update_ets(arena_elite_reward_lev, L, reset_all),
    case Type of
        del ->
            room_feat_mgr:info({arena_elite_do_feat2, L}),
            ets:delete_all_objects(arena_elite_role),
            dets:delete_all_objects(arena_elite_role);
        _ ->
            ok
    end,
    ok.

%% 加载本服所有等级符号精英赛的玩家数据
%% @doc 加载数据
load() ->
    MinLev = arena_elite_data:get_constant(open_person_lev_limit),
    case db:get_all("select rid, srv_id, name, lev, max_power, face_id from role where lev >= ? ", [MinLev], 60000) of
        {ok, L} -> do_load(L, []);
        _ -> []
    end.
do_load([], L) -> L;
do_load([[Rid, SrvId, Name, Lev, Power, FaceId] | T], L) ->
    WinRio = 0.5,
    Star = get_star({Rid, SrvId}),
    Zid = get_zid({Rid, SrvId}),
    R = #c_e_role{id = {Rid, SrvId}, name = Name, lev = Lev, power = Power, face = FaceId, look_id = 110401, score = 1000, elite_lev = 1, win_rio = WinRio, all_star = Star, zid = Zid},
    do_load(T, [R | L]).

%% @doc 获取本服精英赛活跃人数
get_arena_elite_num() ->
    MinLev = arena_elite_data:get_constant(open_person_lev_limit),
    LimitDday = arena_elite_data:get_constant(activity_player_condition),
    LimitTime = date:unixtime() - ?day_s(LimitDday),
    case db:get_one("select count(*) from role where lev >= ? and (logout_time > ? or login_time > ?)", [MinLev, LimitTime, LimitTime], 60000) of
        {ok, Num} -> Num;
        _ -> 0
    end.

get_star(Id) ->
    case role_robot:get_role(Id) of
        {ok, Robot = #role_robot{}} ->
            arena_elite_lib:get_sys_formation_star(Robot);
        _ ->
            arena_elite_data:get_constant(strength_var3)
    end.

%% @doc 加载数据
load_no_login() ->
    case db:get_all("select rid, srv_id from role where lev >= ? and logout_time < ? and login_time < ? ", [100, 1554652800, 1554652800], 60000) of
        {ok, L} -> [{Rid, Sid} || [Rid, Sid] <- L];
        _ -> []
    end.