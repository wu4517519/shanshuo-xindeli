%%----------------------------------------------------
%% 角色分组管理
%% @author whjing2011@gmail.com
%% @end
%%----------------------------------------------------
-module(role_group).
-behaviour(gen_server).
-export([
      join/2
      ,leave/2 
      ,update/1
      ,pack_send/3
      ,send/2
      ,apply/2
      ,cond_send/3
]
).
-export([start_link/0, init/1, handle_call/3, handle_cast/2, handle_info/2, terminate/2, code_change/3]).
-include("common.hrl").
-include("role.hrl").
-include("link.hrl").
-include("role_online.hrl").
-include_lib("stdlib/include/ms_transform.hrl").
-record(state, {}).

%% ----------------------------------------------------
%% 对外接口
%% ----------------------------------------------------

%% @doc 加入所有分组
-spec join(all, #role{}) -> ok.
join(all, #role{pid = RolePid, link = #link{conn_pid = ConnPid}}) ->
    ets:insert(role_group_world, {RolePid, ConnPid}),
    ok;
join(_Type, _Role) ->
    ok.

%% @doc 离开所有分组
-spec leave(all, #role{} | pid()) -> ok.
leave(all, #role{pid = RolePid}) ->
    leave(all, RolePid);
leave(all, RolePid) ->
    ets:delete(role_group_world, RolePid),
    ok.

%% @doc 更新role索引
-spec update(#role{}) -> ok.
update(Role = #role{}) ->
    join(all, Role).


%% @doc 全世界广播
-spec pack_send(atom(), pos_integer(), tuple()) -> ok.
pack_send(Type, Cmd, Data) ->
    Bin = proto_lib:pack(Cmd, Data),
    ?MODULE ! {send_data, Type, Bin}.
    %% send(Type, Bin).

%% @doc 广播数据信息
-spec send(atom(), binary()) -> ok.
send(world, <<>>) -> ok;
send(world, Bin) ->
    do_send(ets:tab2list(role_group_world), Bin);
send({channel, <<"all">>}, Bin) ->
    do_send(ets:tab2list(role_group_world), Bin);
send({channel, Channels}, Bin) when is_list(Channels) ->
    L = [{RolePid, ConnPid} || #role_online{pid = RolePid, conn_pid = ConnPid, channel = Channel} <- ets:tab2list(role_online), lists:member(Channel, Channels)],
    do_send(L, Bin);
send({channel, Channel}, Bin) ->
    Ms = ets:fun2ms(fun(#role_online{pid = Pid, conn_pid = ConnPid, channel = Channel1}) when Channel =:= Channel1 -> {Pid,ConnPid} end),
    do_send(ets:select(role_online, Ms), Bin).

%% @doc 对指定分组的所有角色执行apply
-spec apply(atom() | {atom(), any()}, {atom(), atom(), list()}) -> ok | {error, term()}.
apply(world, MFA) ->
    [role:apply(async, RolePid, MFA) || {RolePid, _} <- ets:tab2list(role_group_world)],
    ok;
apply({channel, Channels}, MFA) when is_list(Channels) ->
    L = [RolePid || #role_online{pid = RolePid, channel = Channel} <- ets:tab2list(role_online), lists:member(Channel, Channels)],
    [role:apply(async, RolePid, MFA) || RolePid <- L],
    ok;
apply({channel, Channel}, MFA) ->
    Ms = ets:fun2ms(fun(#role_online{pid = Pid, channel = Channel1}) when Channel =:= Channel1 -> Pid end),
    L = ets:select(role_online, Ms),
    [role:apply(async, RolePid, MFA) || RolePid <- L],
    ok.

%% @doc 按条件发送
cond_send({province, PName, NeedLev}, Cmd, Data) ->
    Bin = proto_lib:pack(Cmd, Data),
    Ms = ets:fun2ms(fun(#role_online{pid = Pid, conn_pid = ConnPid, lev = Lev, province_name = PName1}) when PName1 =:= PName andalso Lev >= NeedLev -> {Pid,ConnPid} end),
    do_send(ets:select(role_online, Ms), Bin).

%% @hidden
%% @doc 启动角色分组管理器
start_link() ->
    gen_server:start_link({local, ?MODULE}, ?MODULE, [], []).

%% ----------------------------------------------------
%% 内部调用处理
%% ----------------------------------------------------
%% @hidden
init([]) ->
    ?INFO("开始启动..."),
    %% 世界组
    ets:new(role_group_world, [set, public, named_table]),
    State = #state{},
    {ok, State}.

handle_call(_Request, _From, State) ->
    {noreply, State}.

handle_cast(_Msg, State) ->
    {noreply, State}.

handle_info({send_data, Type, Bin}, State) ->
    case get({send_data, Type}) of
        undefined -> 
            erlang:send_after(350, self(), {send_data, Type}),
            put({send_data, Type}, [Bin]);
        Bin1 -> 
            put({send_data,Type}, Bin1 ++ [Bin])
    end,
    {noreply, State};
handle_info({send_data, Type}, State) ->
    send(Type, erase({send_data, Type})),
    {noreply, State};

handle_info(_Info, State) ->
    {noreply, State}.

terminate(_Reason, _State) ->
    ok.

code_change(_OldVsn, State, _Extra) ->
    {ok, State}.

%% ----------------------------------------------------
%% 私有函数
%% ----------------------------------------------------

%% 执行socket数据发送
do_send([], _) -> ok;
do_send([{_, ConnPid} | T], Bin) ->
    ConnPid ! {send_data, Bin},
    do_send(T, Bin).
