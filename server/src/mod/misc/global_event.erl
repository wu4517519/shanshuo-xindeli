%% ---------------------------------------
%% 全局事件
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(global_event).
-behaviour(gen_server).
-export([start_link/0, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-export([reset_timer/0]).
-include("common.hrl").
-define(ZERO_TIME, {0, 0, 1}).
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

reset_timer() ->
    ?MODULE ! reset_timer.

stop() -> ok.

init([]) ->
    ?INFO("开始启动..."),
    Sec = date:next_diff(?ZERO_TIME) * 1000,
    Sec1 = Sec + util:rand(0,100),
    util:set_ms_timer(loop_daily, Sec1, loop_daily),

    SecToFive = date:next_diff({5,0,0}) * 1000 + util:rand(0, 100),
    util:set_ms_timer(loop_five, SecToFive, loop_five),

    util:set_timer(loop_per_hour_init, 10, loop_per_hour_init),
    global_event_listener:app_start(sys_env:get(server_type)),
    util:set_timer(artifact_exchange_ret, artifact_exchange_data:get_const(ref_time), artifact_exchange_ref),
    {ok, undefined}.

handle_call(_Request, _From, State) ->
    {reply, ok, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info(loop_daily, State) ->
    Week = date:day_of_the_week(),
    case catch global_event_listener:loop_daily_zero_hour(sys_env:get(server_type), Week) of
        ok -> ignore;
        {'EXIT', Reason} -> ?ERR("调用错误~w", [Reason]);
        _ -> ignore
    end,
    Sec = date:next_diff(?ZERO_TIME) * 1000,
    Sec1 = Sec + util:rand(0,100),
    util:set_ms_timer(loop_daily, Sec1, loop_daily),
    {noreply, State};

handle_info(loop_five, State) ->
    Week = date:day_of_the_week(),
    case catch global_event_listener:loop_five(sys_env:get(server_type), Week) of
        ok -> ignore;
        {'EXIT', Reason} -> ?ERR("调用错误~w", [Reason]);
        _ -> ignore
    end,

    SecToFive = date:next_diff({5,0,0}) * 1000 + util:rand(0, 100),
    util:set_ms_timer(loop_five, SecToFive, loop_five),
    {noreply, State};

handle_info(reset_timer, State) ->
    Sec = date:next_diff(?ZERO_TIME) * 1000,
    Sec1 = Sec + util:rand(0,100),
    util:set_ms_timer(loop_daily, Sec1, loop_daily),

    SecToFive = date:next_diff({5,0,0}) * 1000 + util:rand(0, 100),
    util:set_ms_timer(loop_five, SecToFive, loop_five),
    ?INFO("重置全局定时器成功，0点刷新剩余ms:~w, 5点刷新剩余ms:~w", [Sec1, SecToFive]),
    {noreply, State};

%% 每小时的循环触发
handle_info(loop_per_hour_init, State) ->
    {_Date, {H, I, S}} = calendar:local_time(),
    Sec = ?minu_s(60 - I) - S,%% 下一个整点的时间
    erlang:send_after(?sec_ms(Sec), ?MODULE, {loop_per_hour, H + 1}),
    %%self()!{loop_per_hour, H},
    {noreply, State};

handle_info({loop_per_hour, Hour}, State) ->
    NextHour = (Hour + 1) rem 24,
    case catch global_event_listener:loop_pm_per_hour(sys_env:get(server_type), Hour) of
        ok -> ignore;
        {'EXIT', Reason} -> ?ERR("调用错误~w", [Reason]);
        _ -> ignore
    end,

    util:set_timer(loop_pm_per_hour, ?hour_s, {loop_per_hour, NextHour}),
    {noreply, State};

handle_info(artifact_exchange_ref, State) ->
    exchange_artifact:notify_ref(),
    util:set_timer(artifact_exchange_ret, artifact_exchange_data:get_const(ref_time), artifact_exchange_ref),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(Reason, _State) ->
    util:unset_all_timer(),
    ?ERR("关闭完成~w", [Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.
