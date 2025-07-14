%%----------------------------------------------------
%% 众神战场管理进程
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(zs_war_mgr).
-behaviour(gen_fsm).
-export(
   [
   zero_update/1
    ,m/0
    ,get_server/0
    ,check_type/0
    ,info/1
    ,info/2
    ,cast/1
    ,cast/2
    ,call/1
    ,call/2
    ,start_link/0
   ]
  ).
-export([init/1, handle_event/3, handle_sync_event/4, handle_info/3, terminate/3, code_change/4]).
-export([idle/2, pre/2, match/2, stat/2]).
-record(state, {
          ts = 0
          ,timeout = 0
          ,type = 0
          ,is_main = false
          ,switch = close
         }).
-include("common.hrl").
-include("role.hrl").
-include("zs_war.hrl").
-include("activity.hrl").

%% @doc 获取服务进程信息
-spec get_server() -> atom() | {node(), atom()}.
get_server() -> 
    case check_type() of 
        {false, ?zs_war_type_group} ->
            case cluster_group:group_main_node() of
                undefined -> ?MODULE;
                MainNode -> {?MODULE, MainNode}
            end;
        _ -> ?MODULE 
    end.

%% @doc GM指令
-spec m() -> ok.
m() ->
    ?INFO("有人输入了下阶段"),
    case check_type() of 
        {false, ?zs_war_type_local} -> gen_fsm:send_event(?MODULE, timeout);
        {true, ?zs_war_type_group} -> 
            cluster_group:group_cast(gen_fsm, send_event, [?MODULE, timeout]);
        {false, ?zs_war_type_group} -> ?INFO("非主服信息，不处理")
    end.

%% @doc INFO信息请求
info(Info) -> 
    info(get_server(), Info).
info(Server, Info) ->
    Server ! Info.

%% @doc cast异步请求
cast(Event) ->
    cast(get_server(), Event).
cast(Server, Event) ->
    gen_fsm:send_all_state_event(Server, Event).

%% @doc call同步请求
call(Event) ->
    call(get_server(), Event).
call(Server, Event) ->
    ?GFCALL(Server, Event).

start_link()->
    gen_fsm:start_link({local, ?MODULE}, ?MODULE, [], []).

%% @doc 0点更新
zero_update(WeekNum) ->
    ?MODULE ! {zero_update, WeekNum}.

init([])->
    ?INFO("开始启动"),
    process_flag(trap_exit, true),
    Week = date:day_of_the_week(),
    IdelTimeout = next_time(Week) * 1000,
    put(role_list, []),  %% 角色信息列表
    put(zone_list, []),  %% 战区列表
    ets:new(zs_war_role, [set, named_table, public, {keypos, 1}]),
    State = #state{ts = date:now(), timeout = IdelTimeout, type = ?zs_war_type_local},
    ?INFO("启动完成"),
    {ok, idle, State, IdelTimeout}.

handle_event(_Event, StateName, State) ->
    continue(StateName, State).

handle_sync_event(_Event, _From, StateName, State) ->
    Reply = ok,
    continue(StateName, Reply, State).

%% 报名状态获取
handle_info({sign_status, RoleId, ConnPid}, StateName, State) ->
    Status = case StateName of 
        pre -> util:if_true(lists:keymember(RoleId, #zs_war_role.id, get(role_list)), 1, 0);
        match -> util:if_true(ets:member(zs_war_role, RoleId), 2, 0);
        _ -> 0
    end,
    sys_conn:pack_send(ConnPid, 21403, {Status}),
    continue(StateName, State);

%% 报名
handle_info({sign, ZsRole}, StateName = pre, State = #state{type = ?zs_war_type_group, is_main = false}) ->
    cluster_group:cast_main(?MODULE, info, [{sign, ZsRole}]),
    continue(StateName, State);
handle_info({sign, ZsRole = #zs_war_role{id = RoleId, pid = RolePid, group = Group}}, StateName = pre, State) ->
    case lists:keyfind(RoleId, #zs_war_role.id, get(role_list)) of 
        false -> 
            #{min_lev := MinLev, max_lev := MaxLev, name := GroupName} = zs_war_data:group_data(Group),
            role:pack_send(proxy, RolePid, 21401, {?true, util:fbin(?T("成功报名~w-~w等级段~ts战场"), [MinLev, MaxLev, GroupName])}),
            put(role_list, [ZsRole | get(role_list)]);
        _ ->
            role:pack_send(proxy, RolePid, 21401, {?true, ?T("已经报名过啦")}),
            put(role_list, lists:keyreplace(RoleId, #zs_war_role.id, get(role_list), ZsRole))
    end,
    continue(StateName, State);
handle_info({sign, ZsRole = #zs_war_role{id = RoleId}}, StateName = match, State) ->
    case ets:lookup(zs_war_role, RoleId) of 
        [{_, ZonePid}] ->
            zs_war_zone:info(ZonePid, {enter, ZsRole});
        _ ->
            find_zone_enter(ZsRole, State)
    end,
    continue(StateName, State);
handle_info({sign, #zs_war_role{pid = RolePid}}, StateName, State) ->
    notice:alert({role_pid, RolePid}, ?T("当前阶段不能报名")),
    continue(StateName, State);

%% 0点更新
handle_info({zero_update, Week}, StateName, State) ->
    IdelTimeout = next_time(Week) * 1000,
    ?INFO("0点处理活动开启时间,week~w, timeout=~w", [Week, IdelTimeout]),
    continue(StateName, State#state{timeout = IdelTimeout, ts = date:now()});

%% 开始控制
handle_info({switch, S}, StateName, State) when S =:= open orelse S =:= close ->
    continue(StateName, State#state{switch = S});

handle_info(_Info, StateName, State) ->
    continue(StateName, State).

terminate(_Reason, _StateName, _State) ->
    ?INFO("开始关闭"),
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, StateName, State, _Extra) ->
    {ok, StateName, State}.
%%--------------------------------------------
%% 状态变化
%%--------------------------------------------

%% 继续下一个状态
continue(StateName, State = #state{ts = Ts, timeout = Timeout}) ->
    {next_state, StateName, State, date:time_left(Timeout, Ts)}.

continue(StateName, Reply, State = #state{ts = Ts, timeout = Timeout}) ->
    {reply, Reply, StateName, State, date:time_left(Timeout, Ts)}.

%% 空闲
idle(timeout, State = #state{switch = close}) ->
    continue(idel, State#state{ts = date:now(), timeout = 86400000});
idle(timeout, State) ->
    {IsMain, Type} = check_type(),
    ?INFO("进入准备状态, ismain:~w type:~w timeout=~w", [IsMain, Type, zs_war_data:get_const(pre_time)]),
    put(role_list, []),  %% 角色信息列表
    put(zone_list, []),  %% 战区列表
    ets:delete_all_objects(zs_war_role),
    Now = date:unixtime(),
    activity_global:set_and_push(?activity_zs_war, ?zs_war_status_ready, [Now + zs_war_data:get_const(pre_time)]),
    notice:broadcast(world, undefined, rumor, color:msg(?T("众神战场~w分钟后将开启，请冒险者速度前往报名!~ts"), [zs_war_data:get_const(pre_time) div 60, {href, {?click_type_zs_war, green, [], ?T("【我要挑战】")}}])),
    continue(pre, State#state{ts = date:now(), timeout = zs_war_data:get_const(pre_time) * 1000, type = Type, is_main = IsMain});
idle(_Any, State) ->
    continue(idle, State).

%% 准备期
pre(timeout, State) ->
    ?INFO("进入正式状态"),
    Now = date:unixtime(),
    activity_global:set_and_push(?activity_zs_war, ?zs_war_status_match, [Now + zs_war_data:get_const(match_time)]),
    start_zone(State),
    notice:broadcast(world, undefined, rumor, color:msg(?T("众神战场现在开启，未报名玩家可点击图标直接参与玩法~ts"), [{href, {?click_type_zs_war, green, [], ?T("【我要挑战】")}}])),
    continue(match, State#state{ts = date:now(), timeout = zs_war_data:get_const(match_time) * 1000});
pre(_Any, State) ->
    continue(pre, State).

%% 正式期
match(timeout, State) ->
    ?INFO("进入结算状态"),
    activity_global:set_and_push(?activity_zs_war, ?zs_war_status_idel, [0]),
    ets:delete_all_objects(zs_war_role),
    [zs_war_zone:info(ZonePid, {stop, timeover}) || #zs_war_zone{pid = ZonePid} <- get(zone_list)],
    continue(stat, State#state{ts = date:now(), timeout = 1000});
match(_Any, State) ->
    continue(match, State).

%% 结算期
stat(timeout, State) ->
    ?INFO("回到空闲状态"),
    put(role_list, []),  %% 角色信息列表
    put(zone_list, []),  %% 战区列表
    role_group:pack_send(world, 21403, {0}),
    Week = date:day_of_the_week(),
    NextTime = next_time(Week) * 1000,
    continue(idle, State#state{ts = date:now(), timeout = NextTime});
stat(_Any, State) ->
    continue(stat, State).

%% 获取下一次开时间
next_time(WeekNum) ->
    OpenDay = date:open_srv_day(),
    OpenLimit = zs_war_data:get_const(limit_day),
    case OpenDay >= OpenLimit of    %% 开服第4天后才开众神战
        true ->
            case lists:member(WeekNum, zs_war_data:get_const(week_days)) of
                true ->
                    date:next_diff(zs_war_data:get_const(start_time));
                _ ->
                    864000
            end;
        _ ->
            864000
    end.

%% @doc 启动战区
start_zone(State) ->
    RL = get(role_list),
    start_group(RL, State).

%% @doc 启动所有组分区
start_group([], _State) ->
    ok;
start_group([R = #zs_war_role{group = Group} | T], State) ->
    {T1, T2} = lists:partition(fun(#zs_war_role{group = Group1}) -> Group =:= Group1 end, T),
    NewRL = util:keys_sort([#zs_war_role.max_power], [R | T1]),
    start_group_zone(Group, 1, State, NewRL),
    start_group(T2, State).

%% 启动战区
start_group_zone(_Group, _Zone, _State, []) ->
    ok;
start_group_zone(Group, Zone, State = #state{type = Type}, RL) ->
    MaxNum = zs_war_data:get_const(zone_real),
    {L1, L2} = list_util:split(MaxNum, RL),
    {AL, BL} = split_camp(L1, 1, [], []),
    case zs_war_zone:start(#{group=>Group, zone=>Zone, a_list=> AL, b_list=>BL, type=>Type}) of 
        {ok, ZonePid} ->
            [set_zone(RoleId, ZonePid) || #zs_war_role{id = RoleId} <- L1],
            put(zone_list, [#zs_war_zone{group = Group, zone=Zone, num=length(L1), pid=ZonePid} | get(zone_list)]);
        ERR ->
            ?ERR("启动战区失败:group:~w zone:~w err:~w", [Group, Zone, ERR])
    end,
    start_group_zone(Group, Zone + 1, State, L2).

%% 划分阵营
split_camp([], _N, A, B) ->
    case util:rand(1,2) of 
        1 -> {A, B};
        _ -> {B, A} 
    end;
split_camp([R1, R2 | T], N, A, B) ->
    split_camp(T, N + 1, [R2 | B], [R1 | A]);
split_camp([R | T], N, A, B) ->
    split_camp(T, N + 1, B, [R | A]).

%% @doc 查找一个战区进入
find_zone_enter(ZsRole = #zs_war_role{id = RoleId, group = Group, pid = RolePid}, State) ->
    MaxNum = zs_war_data:get_const(zone_max),
    case [Z || Z = #zs_war_zone{group = Group1} <- get(zone_list), Group =:= Group1] of 
        [] -> %% 当前组别没有战区
            role:pack_send(proxy, RolePid, 21401, {?true, ?T("报名成功")}),
            start_group_zone(Group, 1, State, [ZsRole]);
        L ->
            MaxNum = zs_war_data:get_const(zone_max),
            case [Z || Z = #zs_war_zone{num = Num} <- L, Num < MaxNum] of 
                [] -> 
                    role:pack_send(proxy, RolePid, 21401, {?true, ?T("报名成功")}),
                    start_group_zone(Group, length(L) + 1, State, [ZsRole]);
                [Zone = #zs_war_zone{pid = ZonePid, num = Num} | _] ->
                    NewZone = Zone#zs_war_zone{num = Num + 1},
                    put(zone_list, lists:keyreplace(ZonePid, #zs_war_zone.pid, get(zone_list), NewZone)),
                    set_zone(RoleId, ZonePid),
                    zs_war_zone:info(ZonePid, {enter, ZsRole}) 
            end
    end.

%% 判断开启类型
check_type() ->
    case sys_env:get(group_id) of 
        0 ->
            {false, ?zs_war_type_local};
        _ ->
            case cluster_group:has_main() of 
                true ->{cluster_group:is_main(), ?zs_war_type_group};
                _ -> 
                    ?ERR("查找不到主服信息,开本服活动", []),
                    {false, ?zs_war_type_local} 
            end
    end.

%% 进入战区
set_zone(RoleId = {_, SrvId}, ZonePid) ->
    ets:insert(zs_war_role, {RoleId, ZonePid}),
    cluster_lib:cast(SrvId, ets, insert, [zs_war_role, {RoleId, ZonePid}]).
