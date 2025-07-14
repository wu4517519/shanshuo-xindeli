%%----------------------------------------------------
%% 远征管理
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(expedition_mgr).
-behaviour(gen_server).
-export([update_data/1]).
-export([info/1, cast/1, call/1, start_link/0]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-record(state, {
    %% 奖励发放定时器
    timer = undefined
}).
-include("common.hrl").
-include("expedition.hrl").
-include("log.hrl").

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
    dets:open_file(expedition_employ, [{file, "./dets/expedition_employ.dets"}, {keypos, #expedition_employ.rid}]),
    ets:new(expedition_employ, [set,named_table, public, {keypos, #expedition_employ.rid}]),
    dets:to_ets(expedition_employ, expedition_employ),

    %% 远征日志
    dets:open_file(expedition_log, [{file, "./dets/expedition_log.dets"}, {keypos, #expedition_log.id}]),
    ets:new(expedition_log, [set,named_table, public, {keypos, #expedition_log.id}]),
    dets:to_ets(expedition_log, expedition_log),

    Ref = erlang:send_after(date:next_diff(0, 0, 0) * 1000 + util:rand(1, 3000), ?MODULE, send_reward),
    NextDiff = date:next_diff({4, 0, 0}),
    util:set_timer(del_expedition_log_timer, NextDiff + util:rand(100, 1000), del_overdue_log),
    State = #state{timer = Ref},
    ?INFO("[~w] 启动完成", [?MODULE]),
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({employ, RoleId, PId}, State) ->
    case ets:lookup(expedition_employ, RoleId) of
        [E = #expedition_employ{list = List, num = AccNum}] ->
            case lists:keyfind(PId, #expedition_employ_p.id, List) of
                EP = #expedition_employ_p{num = Num} ->
                    NewEP = EP#expedition_employ_p{num = Num + 1},
                    NewList = lists:keyreplace(PId, #expedition_employ_p.id, List, NewEP),
                    NewE = E#expedition_employ{list = NewList, num = AccNum + 1},
                    update_data(NewE);
                _ ->
                    skip
            end;
        _ -> skip
    end,
    {noreply, State};
handle_info(send_reward, State = #state{timer = Timer}) ->
    cancel_timer(Timer),
    List = ets:tab2list(expedition_employ),
    send_reward(List),
    ets:delete_all_objects(expedition_employ),
    dets:delete_all_objects(expedition_employ),
    Ref = erlang:send_after(date:next_diff(0, 0, 0) * 1000 + util:rand(1, 3000), ?MODULE, send_reward),
    {noreply, State#state{timer = Ref}};
%% 增加日志
handle_info({add_log, RoleId, GuardId, LogData = #expedition_replay{id = NReplayId}}, State) ->
    OldLog = #expedition_log{list = Logs} = expedition:get_log(RoleId, GuardId),
    combat_replay_mgr:acc_replay_reference(NReplayId),
    {NewLogs, DelLogs} = list_util:split(20, [LogData | Logs]),
    [combat_replay_mgr:dec_replay_reference(ReplayId) || #expedition_replay{id = ReplayId} <- DelLogs],
    ets:insert(expedition_log, OldLog#expedition_log{list = NewLogs}),
    {noreply, State};
handle_info(del_overdue_log, State) ->
    try
        ZeroTime = date:unixtime(zero),
        Fun = fun(RL = #expedition_log{list = Logs}, Acc) ->
                {NewLogs, DelLogs} = lists:partition(fun(#expedition_replay{time = Time}) -> Time > ZeroTime end, Logs), %% 两周以上的录像清除
                [combat_replay_mgr:dec_replay_reference(Temp) || #expedition_replay{id = Temp} <- DelLogs],
                case NewLogs of
                    [_ | _] ->
                        NewRL = RL#expedition_log{list = NewLogs},
                        [NewRL | Acc];
                    _ ->
                        Acc
                end;
            (_, Acc) ->
                Acc
        end,
        L = ets:foldl(Fun, [], expedition_log),
        dets:delete_all_objects(expedition_log),
        ets:delete_all_objects(expedition_log),
        ets:insert(expedition_log, L),
        NextDiff = date:next_diff({4, 0, 0}),
        util:set_timer(del_expedition_log_timer, NextDiff + util:rand(100, 1000), del_overdue_log)
    catch
        _TryC:_TryE ->
            ?ERR("出错啦:~w : ~w error:~w", [_TryC, _TryE, erlang:get_stacktrace()])
    end,
    {noreply, State};
handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ?INFO("关闭完成"),
    d_ets_lib:save(expedition_log),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

send_reward([]) ->
    ok;
send_reward([#expedition_employ{rid = Rid, num = Num} | Rest]) ->
    case Num > 0 of
        true ->
            Cfg = [{ItemId, Val * Num} || {ItemId, Val} <- expedition_data:get_const(drop)],
            mail:send(Rid, {?T("远征派遣奖励"), color:msg(?T("尊敬的冒险者大人，您在远征中派遣的英雄共被借用~ts次，以下为所获奖励，请查收！"), [{green, Num}]), items, Cfg, ?mail_remark_expedition}),
            send_reward(Rest);
        _ ->
            send_reward(Rest)
    end;
send_reward([_Err | Rest]) ->
    ?ERR("错误的远征雇佣格式 [~w]", [_Err]),
    send_reward(Rest).

%% @doc 更新数据
-spec update_data(Data :: [tuple()] | tuple()) -> ok.
update_data(Data) ->
    ets:insert(expedition_employ, Data),
    dets:insert(expedition_employ, Data),
    ok.

%% @doc 取消定时器
cancel_timer(Ref) when is_reference(Ref) ->
    catch erlang:cancel_timer(Ref),
    ok;
cancel_timer(_Ref) ->
    ok.
