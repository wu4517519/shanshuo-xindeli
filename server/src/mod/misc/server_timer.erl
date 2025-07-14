%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%% 非角色进程定时器
%%% @end
%%% Created :  4 Dec 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(server_timer).

-export([
         add/1
         , del/1
         , set/1
         , timer/1
         , clean/0
         , tick/1
        ]).

%% Headers
-include("common.hrl").
-include("timer.hrl").

%% Marcos
-define(timer, pid_timer).

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 非角色进程添加定时器
-spec add(#timer{}) -> ok.
add(Timer = #timer{}) ->
    case get(?timer) of
        #s_timer{ref = Ref, timers = Timers} ->
            catch erlang:cancel_timer(Ref),
            next([Timer | Timers]);
        _ ->
            next([Timer])
    end;
add(Timers = [_ | _]) when is_list(Timers) ->
    case is_timer(Timers) of
        true ->
            case get(?timer) of
                #s_timer{ref = Ref, timers = ServerTimers} ->
                    catch erlang:cancel_timer(Ref),
                    next(Timers ++ ServerTimers);
                _ ->
                    next(Timers)
            end;
        false ->
            ?ERR("非角色进程定时器参数错误[~w]", [Timers]),
            ok
    end;
add(_Unknow) ->
    ?ERR("非角色进程定时器参数错误[~w]", [_Unknow]),
    ok.

-spec add(#timer{}, #s_timer{}) -> ok.
add(Timer, #s_timer{ref = Ref, timers = Timers}) ->
    catch erlang:cancel_timer(Ref),
    next([Timer | Timers]).

%% @doc 非角色进程设置指定定时器
-spec set(#timer{}) -> ok.
set(Timer = #timer{id = Id}) ->
    case get(?timer) of
        STimer = #s_timer{} ->
            NewSTimer = del(Id, STimer),
            add(Timer, NewSTimer);
        _ ->
            add(Timer, #s_timer{})
    end;
set(_Unknow) ->
    ?ERR("非角色进程定时器参数错误[~w]", [_Unknow]),
    ok.

%% @doc 非角色进程删除定时器
-spec del(pos_integer()) -> ok.
del(TimerId) ->
    case get(?timer) of
        STimer = #s_timer{} ->
            DelSTimer = del(TimerId, STimer),
            put(?timer, DelSTimer);
        _ ->
            put(?timer, #s_timer{})
    end.

-spec del(pos_integer(), #s_timer{}) -> ok.
del(_TimerId, STimer = #s_timer{timers = []}) -> STimer;
del(TimerId, #s_timer{ref = Ref, timers = [#timer{id = TimerId} | Timers]}) ->
    %% 删除正在计时状态中的定时器
    erlang:cancel_timer(Ref),
    do_next(Timers);
del(TimerId, STimer = #s_timer{timers = Timers}) ->
    %% 删除非计时状态中的定时器
    STimer#s_timer{timers = lists:keydelete(TimerId, #timer.id, Timers)}.

%% @doc 更新定时器
-spec timer(Label :: keep | remove | ok) -> ok.
timer(Label) ->
    case get(?timer) of
        Stimer = #s_timer{} ->
            timer(Stimer, Label);
        _ ->
            ok
    end.
timer(#s_timer{timers = []}, _Label) -> ok;
timer(#s_timer{timers = [Timer = #timer{times = Times} | Timers]}, Label) ->
    case Label of
        keep when Times =:= 1 ->
            next([Timer#timer{times = 1, next_tick = 0} | Timers]);
        remove when Times =/= 1 ->
            next(Timers);
        Atom when Atom =:= ok orelse Atom =:= keep orelse Atom =:= remove ->
            next([Timer#timer{times = max(-1, Times - 1), next_tick = 0} | Timers]);
        Else ->
            ?ERR("执行定时器{~w}时得到错误的返回值格式: ~w", [Timer, Else]),
            next(Timers)
    end,
    ok.

%% @doc 进程结束时，销毁定时器
clean() ->
    case get(?timer) of
        #s_timer{ref = Ref} ->
            case Ref of
                undefined -> ok;
                _ ->
                    erlang:cancel_timer(Ref)
            end,
            erase(?timer),
            ok;
        _ ->
            ok
    end.

%% @doc 触发器处理返回
tick({ok, {set, Timer}, RtnState}) ->
    set(Timer),
    {ok, RtnState};
tick({ok, {set, Timer}}) ->
    set(Timer),
    ok;
tick({ok, remove, RtnState}) ->
    timer(remove),
    {ok, RtnState};
tick(remove) ->
    timer(remove),
    ok;
tick(_False) ->
    ?DEBUG("定时器返回值:~w", [_False]),
    timer(remove),
    false.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% @doc 创建下一个定时器
-spec next(Timers :: [#timer{}]) -> ok.
next(Timers) ->
    STimer = do_next(Timers),
    put(?timer, STimer),
    ok.

do_next([]) -> %% 最后一个定时器失效
    #s_timer{};
do_next([#timer{times = 0} | Timers]) ->
    do_next(Timers);
do_next([Timer = #timer{next_tick = 0, timeout = To} | Timers]) ->
    Now = date:unixtime(ms),
    NewTimer = Timer#timer{set_time = Now, next_tick = Now + To},
    do_next([NewTimer | Timers]);
do_next(Timers) ->
    Now = date:unixtime(ms),
    L = lists:keysort(#timer.next_tick, Timers),
    [#timer{id = Id, next_tick = Nt} | _] = L,
    T = case Nt - Now of
        Diff when Diff > 0 -> Diff;
        _ -> 100
    end,
    ?DEBUG("下一个定时器[Id:~w][T:~w]", [Id, T]),
    NewRef = erlang:send_after(T, self(), {timer_tick, Id}),
    #s_timer{ref = NewRef, timers = L}.

%% @doc 检查输入的定时器参数
is_timer(#timer{}) -> true;
is_timer([]) -> true;
is_timer([H | Rest]) ->
    case is_timer(H) of
        true -> is_timer(Rest);
        false -> false
    end;
is_timer(_) -> false.
