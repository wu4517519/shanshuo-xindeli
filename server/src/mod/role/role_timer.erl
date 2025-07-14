%%----------------------------------------------------
%% 角色定时器管理
%% @author yeahoo2000@gmail.com
%% @doc 给角色设置一些定时器，以下接口只能在角色进程内调用 尽量确定所有操作都成功后再增加定时器 以确保role与定时器同步
%% @end
%%----------------------------------------------------
-module(role_timer).
-export([
        add/2
        ,del/2
        ,set/2
        ,next/1
        ,tick/1
    ]
).
-include("common.hrl").
-include("role.hrl").
-include("timer.hrl").

%% ----------------------------------------------------
%% 外部接口
%% ----------------------------------------------------

%% @doc 添加定时器
-spec add(#timer{}, #role{}) -> #role{}.
add(Timer, Role = #role{timer = #rtimer{ref = Ref, timers = Timers}}) ->
    catch erlang:cancel_timer(Ref),
    NRole = do_next([Timer | Timers], Role),
    put(last_update_timer, Timer#timer.id),
    %% ?DEBUG("[~ts]添加定时器Key:~w, Id:~w", [Role#role.name, Role#role.timer#rtimer.key, {Timer#timer.id, Timer#timer.m, Timer#timer.f}]),
    NRole.

%% @doc 重置指定定时器
-spec set(#timer{}, #role{}) -> #role{}.
set(Timer = #timer{id = Id}, Role = #role{timer = Rtimer = #rtimer{timers = [#timer{id = Id} | Timers]}}) ->
    add(Timer, Role#role{timer = Rtimer#rtimer{timers = Timers}});
set(Timer = #timer{id = Id}, Role) ->
    Role0 = del(Id, Role),
    add(Timer, Role0).

%% @doc 删除定时器
-spec del(pos_integer(), #role{}) -> #role{}.
del(_TimerId, Role = #role{timer = #rtimer{timers = []}}) -> Role;
del(TimerId, Role = #role{timer = #rtimer{ref = Ref, timers = [#timer{id = TimerId} | Timers]}}) ->
    %% 删除正在计时状态中的定时器
    put(last_update_timer, TimerId),
    erlang:cancel_timer(Ref),
    do_next(Timers, Role);
del(TimerId, Role = #role{timer = Rtimer = #rtimer{timers = Timers}}) ->
    %% 删除非计时状态中的定时器
    Role#role{timer = Rtimer#rtimer{timers = lists:keydelete(TimerId, #timer.id, Timers)}}.

%% @doc 下一个定时器
-spec next(#role{}) -> #role{}.
next(Role = #role{timer = #rtimer{timers = []}}) -> Role;
next(Role = #role{timer = #rtimer{ref = Ref, timers = Timers}}) ->
    catch erlang:cancel_timer(Ref),
    do_next(Timers, Role).

%% @doc 触发定时器
-spec tick(#role{}) -> #role{}.
tick(Role = #role{timer = #rtimer{timers = []}}) -> Role;
tick(Role = #role{name = Name, timer = #rtimer{timers = [Timer = #timer{id = Id, times = Times, m = M, f = F, a = A} | Timers]}}) ->
    NRole = do_next([Timer#timer{times = max(-1, Times - 1), next_tick = 0} | Timers], Role),
    Rtn = case M of
        undefined -> catch erlang:apply(F, [NRole | A]);
        _ -> catch erlang:apply(M, F, [NRole | A])
    end,
    case Rtn of
        keep when Times =:= 1 ->
            set(Timer#timer{times = 1, next_tick = 0}, NRole);
        {keep, NewRole} when is_record(NewRole, role) andalso Times =:= 1 ->
            set(Timer#timer{times = 1, next_tick = 0}, NewRole);
        remove when Times =/= 1 ->
            del(Id, NRole);
        {remove, NewRole} when is_record(NewRole, role) andalso Times =/= 1 ->
            del(Id, NewRole);
        Atom when Atom =:= ok orelse Atom =:= keep orelse Atom =:= remove ->
            NRole;
        {Atom, NewRole = #role{}} when Atom =:= ok orelse Atom =:= keep orelse Atom =:= remove ->
            NewRole;
        Else ->
            ?ERR("角色[~ts]执行定时器{~w}时得到错误的返回值格式: ~w", [Name, Timer, Else]),
            NRole
    end.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 设置下一个定时器
do_next([], Role) -> %% 最后一个定时器失效
    Role#role{timer = #rtimer{}};
do_next([#timer{times = 0} | Timers], Role) ->
    do_next(Timers, Role);
do_next(Timers, Role) ->
    do_do_next(Timers, Role, date:unixtime(ms)).
do_do_next([Timer = #timer{next_tick = 0, timeout = To} | Timers], Role, Now) ->
    NewTimer = Timer#timer{set_time = Now, next_tick = Now + To},
    do_do_next([NewTimer | Timers], Role, Now);
do_do_next(Timers, Role, Now) ->
    L = lists:keysort(#timer.next_tick, Timers),
    [#timer{id = _Id, m = M, next_tick = Nt} | _] = L,
    T = max(100, Nt - Now),
    Key = put('@timer_idx', get('@timer_idx') + 1),
    put(last_time, Now div 1000),
    %% ?DEBUG("[~ts]下一个定时器[Id:~w][Key:~w][T:~w]", [Role#role.name, _Id, Key, T]),
    NewRef = erlang:send_after(T, self(), {timer_tick, Key, M}),
    Role#role{timer = #rtimer{ref = NewRef, key = Key, timers = L}}.
