%% ---------------------------------------
%% @hidden
%% 数据库查询缓冲服务（用于延时sql查询，如写日志
%% 不能直接开启动，依赖sup_db_buffer启动
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(db_buffer_server).
-behaviour(gen_server).
-export([
        
    ]
).
-export([start_link/2, stop/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("db_buffer.hrl").
-record(state, {
        name
        ,mode = once            %% once | batch
        ,interval = ?minu_ms(3) %% 回写间隔
        ,number = 500
        ,sql                    %% binary() | {batch_insert, Tabname::atom(), Keys::[atom()]}
        ,callback               %% {M, F}
        ,len  = 0
        ,queue = queue:new()
    }
).

%% @hidden
%% @spec start_link(Name, Opt) -> {ok, Pid} | {error, Reason}
%% Name = atom()
%% Opt = [{Key, Val}]
%% @doc 启动服务
%% {mode, Mode} 
%% mode -> once | batch
%% interval > int()
%% number -> int()
%% sql -> binary() | {batch_insert, Tabname::atom(), Keys::[atom()]}
start_link(Name, Opt) ->
    case init_opt([{name, Name}|Opt], #state{}) of
        {error, Reason} -> ?DEBUG("here ~w", [Reason]),{error, Reason};
    State ->
        init_opt([{name, Name}|Opt], #state{}),
        gen_server:start_link({local, Name}, ?MODULE, [State], [])
    end.

%% 初始化state
init_opt([], S) -> S;
init_opt([{name, Name}|T], S) ->
    init_opt(T, S#state{name=Name});
init_opt([{mode, Mode}|T], S) ->
    init_opt(T, S#state{mode=Mode});
init_opt([{interval, MS}|_T], _S) when MS < ?sec_ms(5) -> 
    {error, interval_bad_arg};
init_opt([{interval, MS}|T], S) ->
    init_opt(T, S#state{interval=MS});
init_opt([{number, N}|T], S) ->
    init_opt(T, S#state{number=N});
init_opt([{sql, Str}|T], S) when is_list(Str) ->
    init_opt(T, S#state{sql=Str});
init_opt([{sql, {batch_insert, Tab, Keys}}|T], S) ->
    init_opt(T, S#state{sql={batch_insert, Tab, Keys}});
init_opt([{sql, {insert, Str}}|T], S) when is_list(Str) ->
    init_opt(T, S#state{sql={insert, Str}});
init_opt([{callback, {M, F}}|T], S) ->
    %% 判断是否有该函数
    case lists:member({F, 2}, M:module_info(exports)) of
    true -> init_opt(T, S#state{callback={M, F}});
    false -> {error, callback_bad_func}
    end;
init_opt([_|_T], _S) ->
    {error, badarg}.
%% 暂时不启用
%%init_opt([{sql, {return, Mod, Fun, Args}}|T], S) when is_binary(B) ->
%%    init_opt(T, S#state{sql=B}).

stop() -> ok. 

init([State=#state{name=Name, interval=Interval}]) ->
%%    ?ECHO_MODULE_START(Name),
    process_flag(trap_exit, true),
    util:set_ms_timer(writeback_loop, util:rand(1, Interval), writeback),   %% 设置定时器
    {ok, State}.

handle_call(_Request, _From, State) ->
    {reply, ok, State}.
handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({insert, Name, Data = #dbb_data{}}, State = #state{name = Name, queue = Q, len = Len}) ->
    {noreply, State#state{queue = queue:in(Data, Q), len = Len + 1}};
handle_info(writeback, State=#state{interval=Interval}) ->
    NewState = writeback(State),
    util:set_ms_timer(writeback_loop, Interval, writeback),   %% 设置定时器
    {noreply, NewState};
handle_info(writeback_all, State=#state{interval=Interval}) ->
    NewState = writeback(State#state{number=999999}),
    util:set_ms_timer(writeback_loop, Interval, writeback),   %% 设置定时器
    {noreply, NewState};
handle_info({set, Interval, Number}, State=#state{}) ->
    util:set_ms_timer(writeback_loop, Interval, writeback),   %% 设置定时器
    {noreply, State#state{interval=Interval, number=Number}};
handle_info(clear, State = #state{}) ->
    {noreply, State#state{len = 0, queue = queue:new()}};
handle_info(Info, State) ->
    ?ERR("未知消息~w", [Info]),
    {noreply, State}.

terminate(normal, State) ->
    do_stop(State);
terminate(shutdown, State) ->
    do_stop(State);
terminate(Reason, State) ->
    ?ERR("~w", [Reason]),
    do_stop(State).
code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

do_stop(State) ->
    util:unset_all_timer(),
    catch writeback(State#state{number=999999}),
    ok.

%% 根据不同模式进行回写
writeback(State = #state{mode=once, number=Number}) ->
    writeback_once(Number, State);
writeback(State = #state{mode=batch, number=Number}) ->
    writeback_batch(Number, State, []).

%% 单条回写
writeback_once(Number, State = #state{len = Len})
when Number ==0 orelse Len == 0 -> 
    State;
writeback_once(Number, State = #state{len = Len, queue = Q, sql = DefSql, callback = CB}) ->
    {{value, Data}, NewQ} = queue:out(Q),
    case Data of
        #dbb_data{sql=undefined, args=Args} ->%% 使用默认sql
            writeback_once_f1(CB, DefSql, Args);
        #dbb_data{sql=Sql, args=Args} when is_list(Sql) ->      %% 使用插入时的sql
            writeback_once_f1(CB, Sql, Args);
        Data ->  %% 未知类型跳过
            ?ERR("回写数据异常~w", [Data])
    end,
    writeback_once(Number-1, State#state{len = Len - 1, queue = NewQ}).

%% 插入sql
writeback_once_f1(CB, Sql, Args) ->
    case Res = do_query(Sql, Args) of
    {ok, _} -> 
        writeback_once_f2(CB, Res, Args);
    {error, Reason} -> 
        ?ERR("回写操作错误~w", [Reason]),
        writeback_once_f2(CB, Res, Args)
    end.

%% 回调
writeback_once_f2(undefined, _Res, _Args) -> ok;
writeback_once_f2({M, F}, Res, Args) ->
    case catch M:F(Res, Args) of
    {'EXIT', Reason} -> ?ERR("回调失败~w", [Reason]);
    _ -> ok
    end.

%% 批量回写
writeback_batch(Number, State = #state{len = Len, sql = DefSql}, ArgsList)
when Number ==0 orelse Len == 0 ->
    case ArgsList of
        [] -> skip;
        _ -> 
            %% ?INFO("Ids:~w Args:~w", [Ids, ArgsList]),
            case do_query(DefSql, lists:reverse(ArgsList)) of
                {ok, _} -> ok;
                {error, Reason} -> 
                    ?ERR("回写操作错误~w", [Reason])
            end
    end,
    State;
writeback_batch(Number, State = #state{len = Len, queue = Q}, ArgsList) ->
    {{value, Data}, NewQ} = queue:out(Q),
    NewState = State#state{len = Len - 1, queue = NewQ},
    case Data of
        #dbb_data{args=Args} ->  
            writeback_batch(Number-1, NewState, [Args|ArgsList]);
        Data ->  %% 未知类型跳过
            ?ERR("回写数据异常~w", [Data]),
            writeback_batch(Number, NewState, ArgsList)
    end.

do_query({insert, Str}, Args) ->
    db:insert(Str, Args);
do_query({batch_insert, DBTab, Keys}, Args) ->
    db:batch_insert(DBTab, Keys, Args);
do_query(MFA = {M, F, A}, Args) ->
    case catch apply(M, F, A) of 
    Sql when is_list(Sql) -> db:execute(Sql, Args);
    Reason -> {error, {bad_mfa, MFA, Reason}}
    end;
do_query(Sql, Args) ->
    db:execute(Sql, Args).
