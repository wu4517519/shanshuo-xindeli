%%----------------------------------------------------
% 公会进程
%% 
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(guild).
-behaviour(gen_server).
-export([
    apply/3
    ,sync_cache/2
    ,update_element/2
    ,unset_timer/1
    ,set_timer/5
]).
-export([info/2, cast/2, call/2, start_link/2]).
-export([init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("guild.hrl").
-include("map.hrl").
-include("say.hrl").
-include("log.hrl").

%% @doc 同步公会数据到ets 统一由公会进程调用
-spec sync_cache(#guild{}, true|false) -> ok.
sync_cache(G, true) when is_record(G, guild) ->
    guild_rank:in_rank(G),
    ets:insert(guild_list, G);
sync_cache(G, false) when is_record(G, guild) ->
    ets:insert(guild_list, G);
sync_cache(_G, _) ->
    skip.

%% @doc 同步指定字段数据到ets 由公会进程同步处理
-spec update_element(#guild{}|guild_id(), list()) -> ok.
update_element(Guild = #guild{id = GuildId}, PosL = [Pos | _]) when is_integer(Pos) ->
    update_element(GuildId, [{P, element(P, Guild)} || P <- PosL]);
update_element(#guild{id = GuildId}, DataL) ->
    update_element(GuildId, DataL);
update_element(GuildId = {_,_}, DataL = [{_,_} | _]) ->
    ets:update_element(guild_list, GuildId, DataL);
update_element(_, _) -> ok.

%% @doc 公会回调
-spec apply(T, Guild, Mfa) -> ok | {error, not_pid} | {error, self_call} | Reply when
    T :: async | sync,
    Guild :: pid() | {non_neg_integer(), bitstring(), non_neg_integer()},
    Mfa :: {F} | {F, A} | {M, F, A},
    M :: atom(),
    F :: function() | atom(),
    A :: list(),
    Reply :: term().
apply(T, {GuildId, GSrvId}, Mfa) ->
    case guild_lib:pid({GuildId, GSrvId}) of
        {ok, GuildPid} ->
            guild:apply(T, GuildPid, Mfa);
        _ ->
            ?ERR("无法获取公会[~w,~s]的进程，无法执行[~w]",[GuildId, GSrvId, Mfa]),
            {error, not_pid}
    end;
apply(async, all, Mfa) ->
    [?MODULE:apply(async, GPid, Mfa) || {_, GPid} <- ets:tab2list(guild_pids)];
apply(async, GuildPid, _Mfa) when not is_pid(GuildPid) ->
    ?ERR("公会回调使用非PID:~w，无法调用[~w]",[GuildPid, _Mfa]),
    ok;
apply(async, GuildPid, {F}) ->
    GuildPid ! {apply_async, {F}},
    ok;
apply(async, GuildPid, {F, A}) ->
    GuildPid ! {apply_async, {F, A}},
    ok;
apply(async, GuildPid, {M, F, A}) ->
    GuildPid ! {apply_async, {M, F, A}},
    ok;
apply(sync, GuildPid, _Mfa) when not is_pid(GuildPid) ->
    {error, not_pid};
apply(sync, GuildPid, Mfa) when self() =:= GuildPid ->
    ?ERR("调用者[~w]执行apply[~w]时发生错误：调用了自身", [util:get_stacktrace(), Mfa]),
    {error, self_call};
apply(sync, GuildPid, {F}) ->
    ?CALL(GuildPid, {apply_sync, F});
apply(sync, GuildPid, {F, A}) ->
    ?CALL(GuildPid, {apply_sync, {F, A}});
apply(sync, GuildPid, {M, F, A}) ->
    ?CALL(GuildPid, {apply_sync, {M, F, A}}).

%% @doc IFNO信息请求
info(Pid, Info) when is_pid(Pid) -> Pid ! Info;
info(_Pid, _Info) -> not_pid.

%% @doc CAST信息请求
cast(Pid, Info) when is_pid(Pid) -> gen_server:cast(Pid, Info);
cast(_Pid, _Info) -> not_pid.

%% @doc CALL同步调用
call(Pid, Info) when is_pid(Pid) -> ?CALL(Pid, Info);
call(_Pid, _Info) -> not_pid.

start_link(G = #guild{id = {Gid,GSrvId}}, Mode) ->
    LocalName = list_to_atom(lists:concat(["guild_", Gid, "_", bitstring_to_list(GSrvId)])),
    gen_server:start_link({local, LocalName}, ?MODULE, [G, Mode], []).

init([G = #guild{id = Gid, name = Gname, members = Mems, leader_id = LeaderId, vice_leader_mail = Flag1, normal_mail = Flag2}, Mode]) ->
    ?INFO("[~w] 公会[~ts]正在启动:~w...", [?MODULE, Gname, Mode]),
    process_flag(trap_exit, true),
    [guild_member:add(RoleId, Gid) || #guild_member{id = RoleId} <- Mems],
    ets:insert(guild_pids, {Gid,self()}),
    Power = lists:sum([Power || #guild_member{power = Power} <- Mems]),
    NewG = G#guild{pid = self(), cache = #guild_cache{}, sync = 0, power = Power},
    put(guild_loop_idx, 0),
    util:set_timer(loop_timer, util:rand(50, 100), loop),
    case lists:keyfind(LeaderId, #guild_member.id, Mems) of
        #guild_member{login_time = LoginTime, name = Name, id = Id} ->
            case Flag1 =:=0 of
                true ->
                    set_timer(vice_leader_mail, LoginTime, Name, Id, 1, 0);
                _ ->
                    set_timer(vice_leader_mail, LoginTime, Name, Id, 1)
            end,
            case Flag2 =:= 0 of
                true ->
                    set_timer(normal_mail, LoginTime, Name, Id, 2, 0);
                _ ->
                    set_timer(normal_mail, LoginTime, Name, Id, 2)
            end;
        _ ->
            skip
    end,
    sync_cache(NewG, true),
    case Mode of 
        create -> 
            log_http:guild_sync(NewG);
        _ -> skip
    end,
    ?MODULE:apply(async, self(), {guild_mem_red_packet, load, []}),
    ?MODULE:apply(async, self(), {guild_merge, load, []}),
    %%启动公会宝库
    guild_marketplace:init_marketplace(Gid),
    erlang:send_after(10000, self(), init_monopoly_dungeons),
    ?INFO("[~w] 公会[~ts]启动完成", [?MODULE, Gname]),
    {ok, NewG}.

unset_timer(Name) ->
    util:unset_timer(Name).

set_timer(Name, LoginTime, LeadName, LeadId, Type, 0) ->    %% 邮件状态重置后若Time<0，延迟10s发送
    Now = date:unixtime(),
    case Type of
        1 ->
            Time = (LoginTime + ?day_s(guild_data:get_const(impeach_offline_day1))) - Now,
            case Time > 0 of
                false ->
                    util:set_timer(Name, 10, {Name, LeadName, LeadId});
                _ ->
                    util:set_timer(Name, Time, {Name, LeadName, LeadId})
            end;
        _ ->
            Time = (LoginTime + ?day_s(guild_data:get_const(impeach_offline_day2))) - Now,
            case Time > 0 of
                false ->
                    util:set_timer(Name, 10, {Name, LeadName, LeadId});
                _ ->
                    util:set_timer(Name, Time, {Name, LeadName, LeadId})
            end
    end.
set_timer(Name, LoginTime, LeadName, LeadId, Type) ->
    Now = date:unixtime(),
    case Type of
        1 ->
            Time = (LoginTime + ?day_s(guild_data:get_const(impeach_offline_day1))) - Now,
            case Time > 0 of
                false ->
                    skip;
                _ ->
                    util:set_timer(Name, Time, {Name, LeadName, LeadId})
            end;
        _ ->
            Time = (LoginTime + ?day_s(guild_data:get_const(impeach_offline_day2))) - Now,
            case Time > 0 of
                false ->
                    skip;
                _ ->
                    util:set_timer(Name, Time, {Name, LeadName, LeadId})
            end
    end.

%% 执行同步apply操作
handle_call({apply_sync, {F}}, _From, State) ->
    handle_apply_sync_return(catch erlang:apply(F, [State]), {undefined, F, []}, State);
handle_call({apply_sync, {F, A}}, _From, State) ->
    handle_apply_sync_return(catch erlang:apply(F, [State | A]), {undefined, F, A}, State);
handle_call({apply_sync, {M, F, A}}, _From, State) ->
    handle_apply_sync_return(catch erlang:apply(M, F, [State | A]), {M, F, A}, State);

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.


%% 执行异步apply操作
handle_info({apply_async, {T,F}}, State) when is_integer(T) andalso is_tuple(F) ->
    erlang:send_after(T, self(), {apply_async, F}),
    {noreply, State};
handle_info({apply_async, {Min,Max,F}}, State) when is_integer(Min) andalso is_integer(Max) andalso is_tuple(F) ->
    erlang:send_after(util:rand(Min,Max), self(), {apply_async, F}),
    {noreply, State};
handle_info({apply_async, {Key,T,F}}, State) when is_integer(T) andalso is_tuple(F) ->
    util:set_ms_timer(Key, T, self(), {apply_async, F}),
    {noreply, State};
handle_info({apply_async, {F}}, State) ->
    handle_apply_async_return(catch erlang:apply(F, [State]), {undefined, F, []}, State);
handle_info({apply_async, {F, A}}, State) ->
    handle_apply_async_return(catch erlang:apply(F, [State | A]), {undefined, F, A}, State);
handle_info({apply_async, {M, F, A}}, State) ->
    handle_apply_async_return(catch erlang:apply(M, F, [State | A]), {M, F, A}, State);

%% 给副会长发送邮件提醒弹劾
handle_info({vice_leader_mail, LeadName, LeadId}, State = #guild{name = Name, members = Members, vice_leader_mail = Flag1}) ->
    MembersId = [MId || #guild_member{id = MId, post = Post} <- Members, Post =:= ?guild_post_vice_leader],
    Msg1 = color:msg(?T("亲爱的冒险者大人，您是~ts公会的副会长，您的会长~ts已经超过三天没有登录游戏了，您可以发起对会长的弹劾，弹劾成功您将继任会长。"), [{green, Name}, {name, LeadId, LeadName}]),
    Msg2 = ?T("<div fontsize=24 fontcolor=#289b14 href='mail'> 点我前往</div>"),
    Content = <<Msg1/binary, Msg2/binary>>,
    mail:send(MembersId, {?T("可弹劾会长通知"), Content, [], [],  ?LS("可弹劾会长通知"), ?day_s + date:unixtime()}),
    NewState = case Flag1 =:=0 of
                   true ->
                       State#guild{vice_leader_mail = 1};
                   _ ->
                       State
               end,
    {noreply, NewState};

%% 给普通成员发送邮件提醒弹劾
handle_info({normal_mail, LeadName, LeadId}, State = #guild{name = Name, members = Members, normal_mail = Flag2}) ->
    MembersId = [MId || #guild_member{id = MId, post = Post} <- Members, Post =:= ?guild_post_normal],
    Msg1 = color:msg(?T("亲爱的冒险者大人，您是~ts公会的成员，您的会长~ts已经超过七天没有登录游戏了，您可以发起对会长的弹劾，弹劾成功您将继任会长。"), [{green, Name}, {name, LeadId, LeadName}]),
    Msg2 = ?T("<div fontsize=24 fontcolor=#289b14 href='mail'> 点我前往</div>"),
    Content = <<Msg1/binary, Msg2/binary>>,
    mail:send(MembersId, {?T("可弹劾会长通知"), Content, [], [],  ?LS("可弹劾会长通知"), ?day_s + date:unixtime()}),
    NewState = case Flag2 =:=0 of
                   true ->
                       State#guild{normal_mail = 1};
                   _ ->
                       State
               end,
    {noreply, NewState};

%% 公会聊天信息
handle_info({say, Msg, IsSave}, State) ->
    case IsSave of 
        true ->
            NewL = case util:get(guild_say_list, []) of 
                [_I1,I2,I3,I4,I5,I6,I7,I8,I9,I10] -> [I2,I3,I4,I5,I6,I7,I8,I9,I10, {date:unixtime(), Msg}];
                L -> L ++ [{date:unixtime(), Msg}]
            end,
            put(guild_say_list, NewL);
        _ -> skip 
    end,
    guild_member:pack_send(State, all, 12761, Msg),
    {noreply, State};

%% 上线推送聊天信息
handle_info({say_push, ConnPid}, State) ->
    To = date:unixtime() - ?hour_s(6),
    case [{RInfo, Channel, Len, Msg, Time} || {Time, {RInfo, Channel, Len, Msg, _}} <- util:get(guild_say_list, []), Time > To] of
        L = [_ | _] -> role:pack_send(ConnPid, 12766, {?say_channel_guild, L});
        _ -> skip 
    end,
    {noreply, State};

%% 删除指定角色的聊天信息
handle_info({del_say, {Rid,SrvId}}, State) ->
    NewL = [I || I = {_XTime, {[R], _XChannel, _XLen, _XMsg}} <- util:get(guild_say_list, []), (element(1, R) =/= Rid orelse element(2,R) =/= SrvId)],
    put(guild_say_list, NewL),
    {noreply, State};

%% 循环处理
handle_info(loop, State = #guild{sync = Sync}) ->
    Idx = put(guild_loop_idx, get(guild_loop_idx) + 1),
    NewState = if 
        Idx rem 3 =:= 2 ->
            update_power(State);
        true -> 
            State 
    end,
    NewSync = case Sync >= 2 of 
         true -> 
            spawn(fun() -> guild_mgr:save(State) end),
            sys_gc:gc(self()),
            0;
         _ -> Sync
    end,
    util:set_timer(loop_timer, 30, loop),
    {noreply, NewState#guild{sync = NewSync}};

%%增加公会活跃度
handle_info({add_vitality, AddVal}, State = #guild{vitality = OldVal}) ->
    NewState = State#guild{vitality = OldVal + AddVal},
    sync_cache(NewState, false),
    {noreply, NewState};
%%初始化圣夜奇境
handle_info(init_monopoly_dungeons, State = #guild{id = Gid}) ->
    monopoly_dungeons:init_dungeons(Gid),
    {noreply, State};

%% 关闭公会
handle_info({stop, Reason}, State) ->
    ?INFO("公会[~ts]接收到关闭信息:~w", [State#guild.name, Reason]),
    {stop, Reason, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State = #guild{}) ->
    catch ets:delete(guild_pids, _State#guild.id),
    ?INFO("公会[~ts]关闭:~w", [_State#guild.name, _Reason]),
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% 处理异步apply的返回值
handle_apply_async_return({nosync, NewState}, _Mfa, _State) when is_record(NewState, guild) ->
    {noreply, NewState};
handle_apply_async_return({ok, NewState}, _Mfa, _State) when is_record(NewState, guild) ->
    sync_cache(NewState, true),
    {noreply, NewState};
handle_apply_async_return({sync, NewState = #guild{sync = Sync}}, _Mfa, _State) ->
    sync_cache(NewState, true),
    {noreply, NewState#guild{sync = Sync + 1}};
handle_apply_async_return(ok, _Mfa, State) ->
    {noreply, State};
handle_apply_async_return({stop, Reason, NewState}, _Mfa, _State) when is_record(NewState, guild) ->
    {stop, Reason, NewState};
handle_apply_async_return(Else, {M, F, A}, State) ->
    ?ERR("公会[~ts]执行{~w, ~w, ~w}时得到错误的返回值格式:~w", [State#guild.name, M, F, A, Else]),
    {noreply, State}.

%% 处理同步apply的返回值
handle_apply_sync_return({ok, Reply, NewState}, _Mfa, _State) when is_record(NewState, guild) ->
    sync_cache(NewState, true),
    {reply, Reply, NewState};
handle_apply_sync_return({sync, Reply, NewState = #guild{sync = Sync}}, _Mfa, _State) ->
    sync_cache(NewState, true),
    {reply, Reply, NewState#guild{sync = Sync + 1}};
handle_apply_sync_return({ok, Reply}, _Mfa, State) ->
    {reply, Reply, State};
handle_apply_sync_return({stop, Reason, Reply}, _Mfa, State) ->
    {stop, Reason, Reply, State};
handle_apply_sync_return({stop, Reason, Reply, NewState}, _Mfa, _State) when is_record(NewState, guild) ->
    {stop, Reason, Reply, NewState};
handle_apply_sync_return(Else, {M, F, A}, State) ->
    ?ERR("公会[~ts]同步执行{~w, ~w, ~w}时得到错误的返回值格式:~w", [State#guild.name, M, F, A, Else]),
    {reply, Else, State}.

%% @doc 更新公会战力
update_power(Guild = #guild{members = Members, power = OldPower}) ->
    case erase(guild_member_update) of 
        ?true ->
            case lists:sum([Power || #guild_member{power = Power} <- Members]) of
                OldPower -> Guild;
                NewPower -> 
                    NewGuild = Guild#guild{power = NewPower},
                    guild_rank:in_rank(NewGuild),
                    update_element(NewGuild, [#guild.power]),
                    NewGuild
            end;
        _ ->
            Guild 
    end.
