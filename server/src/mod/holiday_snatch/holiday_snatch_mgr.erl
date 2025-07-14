%%----------------------------------------------------
%% 
%%
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(holiday_snatch_mgr).
-behaviour(gen_server).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([
    get_info/0
    ,get_log/0
]).
-record(state, {type = cluster, zone_pid = 0}).
-include("common.hrl").
-include("holiday_snatch.hrl").
-include("holiday.hrl").

%% @doc 获取夺宝商品信息
get_info() ->
    case ets:lookup(holiday_snatch_info, info) of
        [{info, Infos} | _] -> Infos;
        _ -> []
    end.

%% @doc 获取日志
get_log() ->
    case ets:lookup(holiday_snatch_info, logs) of
        [{logs, Logs} | _] -> Logs;
        _ -> []
    end.

%% @doc IFNO信息请求
info(Info) -> ?MODULE ! Info.

%% @doc CAST信息请求
cast(Info) -> gen_server:cast(?MODULE, Info).

%% @doc CALL同步调用
call(Info) ->
    ?CALL(?MODULE, Info).

start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

init([]) ->
    ?INFO("[~w] 正在启动...", [?MODULE]),
    process_flag(trap_exit, true),

    %% 缓存夺宝详细数据 找不到数据时向大世界管理进程请求
    ets:new(holiday_snatch_info, [set, named_table, public, {keypos, 1}]),

    %% 缓存夺宝日志数据 接受推送 每隔3小时去同步最新的
    ets:new(holiday_snatch_log, [set, named_table, public, {keypos, 1}]),

    %% 上传战区分组所需信息
    put(arena_elite_update_zone_info, erlang:send_after(360 * 1000 + util:rand(1, 180000), self(), update_zone_role_info)),
    put(arena_elite_update_log, erlang:send_after(360 * 1000 + util:rand(1, 180000), self(), update_zone_log)),

    State = #state{},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

%% 同步日志
handle_info(update_zone_log, State = #state{zone_pid = ZonePid}) ->
    catch ZonePid ! {update_log, self()},
    put(arena_elite_update_log, erlang:send_after(3600 * 1000 + util:rand(1, 1800000), self(), update_zone_log)),
    {noreply, State};

%% 上传游戏服活跃人数
handle_info(update_zone_role_info, State = #state{}) ->
    SrvId = sys_lib:srv_id(),
    Num = get_alive_num(),
    OPenTime = sys_env:get(open_timestamp),
    big_world_lib:cast(center_all, c_holiday_snatch_mgr, info, [{update_zone_role_info, {SrvId, Num, OPenTime, []}}]),
    case big_world_lib:center_node() == cluster_lib:center_node() of
        true ->
            skip;
        _ ->
            cluster_lib:cast(center, c_holiday_snatch_mgr, info, [{update_zone_role_info, {SrvId, Num, OPenTime, []}}])
    end,
    {noreply, State};

%% 收到中央服/大世界服连接成功后 请求同步数据
handle_info({sync_data, cluster}, State = #state{type = big_world}) ->
    {noreply, State};
handle_info({sync_data, cluster}, State) ->
    cluster_lib:cast(center, c_holiday_snatch_mgr, info, [{sync_data, sys_lib:srv_id(), self()}]),
    {noreply, State};
handle_info({sync_data, big_world}, State) ->
    big_world_lib:cast(center, c_holiday_snatch_mgr, info, [{sync_data, sys_lib:srv_id(), self()}]),
    {noreply, State};

%% 中央服/大世界服返回数据
handle_info({sync_status_to_zone, _StateName, _Ts, _TimeOut, _ZonePid, cluster}, State = #state{type = big_world}) ->
    {noreply, State};
handle_info({sync_status_to_zone, StateName, Ts, TimeOut, ZonePid, Type}, State) ->
    ?INFO("同步了~w数据, 当前处在~w", [Type, State#state.type]),
    sys_env:save(holiday_snatch_state, {StateName, Ts, TimeOut}),
    catch ZonePid ! {sync_data, self()},
    sys_env:save(holiday_snatch_pid, ZonePid),
    push_info(),
    {noreply, State#state{type = Type, zone_pid = ZonePid}};
handle_info({sync_status_to_zone2, _StateName, _Ts, _TimeOut, cluster}, State = #state{type = big_world}) ->
    {noreply, State};
handle_info({sync_status_to_zone2, StateName, Ts, TimeOut, Type}, State) ->
    ?INFO("同步了~w数据, 当前处在~w", [Type, State#state.type]),
    sys_env:save(holiday_snatch_state, {StateName, Ts, TimeOut}),
    push_info(),
    {noreply, State#state{type = Type}};

%% 分组进程交互处理
handle_info({update_zone_pid, _ZonePid, cluster}, State = #state{type = big_world}) ->
    {noreply, State};
handle_info({update_zone_pid, ZonePid, Type}, State) ->
    ?INFO("同步了~w数据, 当前处在~w", [Type, State#state.type]),
    sys_env:save(holiday_snatch_pid, ZonePid),
    catch ZonePid ! {sync_data, self()},
    {noreply, State#state{zone_pid = ZonePid}};
handle_info({sync_status_to_zone_by_zone, _Flag, _PushInfo, cluster, _ZonePid}, State = #state{type = big_world}) ->
    {noreply, State};
handle_info({sync_status_to_zone_by_zone, Flag, PushInfo, Type, ZonePid}, State) ->
    ?INFO("同步了~w数据, 当前处在~w", [Type, State#state.type]),
    ets:insert(holiday_snatch_info, {info, PushInfo}),
    push_info(),
    sys_env:save(holiday_snatch_pid, ZonePid),
    case sys_env:get(holiday_snatch_state) of
        {open, _, _} when Flag == ?true ->
            case holiday_lib:get_open_holiday([?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch]) of
                #holiday{} ->
                    Msg = color:msg(?T("勇者夺宝活动宝物又刷新了，快来参与吧，下一名幸运儿就是你！~ts"), [{href, {?click_type_holiday_snatch, green, [], ?T("【前往查看】")}}]),
                    notice:broadcast(world, undefined, rumor_left_top, Msg);
                _ ->
                    ok
            end;
        _ -> ok
    end,
    {noreply, State};

handle_info({sync_status_to_zone_by_zone_one, _Flag, _Info, cluster, _ZonePid}, State = #state{type = big_world}) ->
    {noreply, State};
handle_info({sync_status_to_zone_by_zone_one, Flag, Info = #holiday_snatch_info{pos = Pos}, Type, ZonePid}, State) ->
    PushInfo = get_info(),
    NewPushInfo = lists:keystore(Pos, #holiday_snatch_info.pos, PushInfo, Info),
    ets:insert(holiday_snatch_info, {info, NewPushInfo}),
    push_info(),
    sys_env:save(holiday_snatch_pid, ZonePid),
    case sys_env:get(holiday_snatch_state) of
        {open, _, _} when Flag == ?true ->
            case holiday_lib:get_open_holiday([?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch]) of
                #holiday{} ->
                    Msg = color:msg(?T("勇者夺宝活动宝物又刷新了，快来参与吧，下一名幸运儿就是你！~ts"), [{href, {?click_type_holiday_snatch, green, [], ?T("【前往查看】")}}]),
                    notice:broadcast(world, undefined, rumor_left_top, Msg);
                _ ->
                    ok
            end;
        _ -> ok
    end,
    {noreply, State};

handle_info({update_log, Logs}, State) ->
    ets:insert(holiday_snatch_info, {logs, lists:sublist(Logs, 300)}),
    push_info(),
    {noreply, State};

handle_info({add_new_log, Log}, State) ->
    Logs = get_log(),
    ets:insert(holiday_snatch_info, {logs, lists:sublist([Log | Logs], 300)}),
    push_info(),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

push_info() ->
    case holiday_lib:get_open_holiday([?hd_3029_snatch, ?hd_93029_snatch, ?hd_993029_snatch]) of
        #holiday{} ->
            role_group:apply(world, {holiday_snatch_lib, info, []});
        _ -> ok
    end.

%% @doc 获取本服活跃人数
get_alive_num() ->
    MinLev = 10,
    LimitDday = holiday_snatch_data:get_constant(alive_day),
    LimitTime = date:unixtime() - ?day_s(LimitDday),
    case db:get_one("select count(*) from role where lev >= ? and (logout_time > ? or login_time > ?)", [MinLev, LimitTime, LimitTime], 60000) of
        {ok, Num} -> Num;
        _ -> 0
    end.
