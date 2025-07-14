%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 16. 五月 2017 20:09
%%%-------------------------------------------------------------------
-module(role_buff).

-include("buff.hrl").
-include("role.hrl").
-include("timer.hrl").
-include("common.hrl").

%% API
-export([init/0
    ,login/1
    ,push/1
    ,try_add_buff/2
    ,add_buff/2
    ,del_buff/2
    ,has_buff/2
    ,find_buff/2
    ,buff_timeout/2
    ,coin_times/1
    ,exp_times/1
    ,sum_buff_attr/1
]).

init() ->
    #role_buff{}.

%% @doc 角色登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_buff = RB = #role_buff{buff_list = BuffList}}) ->
    Now = date:unixtime(),
    NewBuffList = [Buff || Buff = #role_buff_data{end_time = EndTime} <- BuffList, EndTime > Now],
    NRole = Role#role{m_buff = RB#role_buff{buff_list = NewBuffList}},
    {ok, start_buff_timer(NRole, NewBuffList)}.

%% @doc 推送buff列表
-spec push(#role{}) -> ok.
push(Role = #role{m_buff = #role_buff{buff_list = BuffList}}) ->
    Now = date:unixtime(),
    BuffReply = [{Bid, EndTime - Now} || #role_buff_data{bid = Bid, end_time = EndTime} <- BuffList],
    role:pack_send(Role, 16801, {BuffReply}),
    ok.

%% @doc 尝试加战斗外buff
-spec try_add_buff(#role{}, integer()) -> {ok, #role{}}.
try_add_buff(Role, BuffId) ->
    case add_buff(Role, BuffId) of 
        {ok, NRole} -> {ok, NRole};
        _ -> {ok, Role}
    end.

%% @doc 加战斗外buff
-spec add_buff(#role{}, integer()) -> {ok, #role{}} | {false, binary()}.
add_buff(Role, Bid) when is_integer(Bid) ->
    case buff_data:get_buff(Bid) of
        #buff_data{} = BuffData ->
            add_buff(Role, BuffData);
        _ ->
            {false, ?T("配置数据不存在")}
    end;
add_buff(Role, BuffData) ->
    case do_add_buff(Role, BuffData) of 
        {ok, NewR} ->
            push(NewR),
            {ok, NewR};
        {false, Reason} ->
            {false, Reason}
    end.

%% @doc 删除BUFF
-spec del_buff(#role{}, pos_integer()) -> {ok, #role{}}.
del_buff(Role = #role{m_buff = RB = #role_buff{buff_list = BuffList}}, BuffId) ->
    case lists:keyfind(BuffId, #role_buff_data.bid, BuffList) of
        false ->
            {ok, Role};
        _Buff ->
            NRole = Role#role{m_buff = RB#role_buff{buff_list = lists:keydelete(BuffId, #role_buff_data.bid, BuffList)}},
            notify_buff_remove(NRole, BuffId),
            {ok, NRole}
    end.

%% @doc 判断BUFF是否存在
-spec has_buff(#role{}, pos_integer()) -> true | false.
has_buff(#role{m_buff = #role_buff{buff_list = BuffList}}, BuffId) ->
    lists:keymember(BuffId, #role_buff_data.bid, BuffList).

%% @doc 判断BUFF是否存在
-spec find_buff(#role{}, pos_integer()) -> false | #role_buff_data{}.
find_buff(#role{m_buff = #role_buff{buff_list = BuffList}}, BuffId) ->
    lists:keyfind(BuffId, #role_buff_data.bid, BuffList).

%% @doc buff超时的回调
-spec buff_timeout(#role{}, BuffId::pos_integer()) -> {ok, #role{}}.
buff_timeout(Role = #role{m_buff = RB = #role_buff{buff_list = BuffList}}, BuffId) ->
    case lists:keyfind(BuffId, #role_buff_data.bid, BuffList) of
        #role_buff_data{} ->
            NewRole = Role#role{m_buff = RB#role_buff{buff_list = lists:keydelete(BuffId, #role_buff_data.bid, BuffList)}},
            notify_buff_remove(NewRole, BuffId),
            {ok, NewRole};
        false ->
            {ok, Role}
    end.

%% @doc 金币倍数
-spec coin_times(#role{}) -> integer().

coin_times(Role) ->
    case has_double(Role, coin) of
        false -> 1;
        {true, N} -> N
    end.

%% @doc 经验倍数

exp_times(Role) ->
    case has_double(Role, exp) of
        false -> 1;
        {true, N} -> N
    end.



%%%% ....................internel.....................

%% @ Type ::coin | exp

has_double(#role{m_buff = #role_buff{buff_list = BuffList}}, Type) ->
    AllEffects = lists:flatten([Effect || #role_buff_data{effect = Effect} <- BuffList]),
    case lists:sum([N || {EffectType, N} <- AllEffects, EffectType =:= Type]) of
        0 -> false;
        Sum -> {true, Sum}
    end.

do_add_buff(Role = #role{m_buff = RB = #role_buff{buff_list = BuffList}}, BuffData = #buff_data{bid = Bid1, group = Group, seconds = Seconds, type = Type}) ->
    case lists:keyfind(Group, #role_buff_data.group, BuffList) of
        false ->
            RoleBuffData = to_role_buff_data(BuffData),
            NewRole = Role#role{m_buff = RB#role_buff{buff_list = [RoleBuffData | BuffList]}},
            NewRole1 = start_buff_timer(NewRole, RoleBuffData),
            {ok, NewRole1};
        #role_buff_data{bid = Bid2} when Bid2 > Bid1 ->
            {false, ?T("更高级BUFF已存在")};
        #role_buff_data{} when Type =:= replace ->
            NewRoleBuffData = to_role_buff_data(BuffData),
            NewList = lists:keyreplace(Group, #role_buff_data.group, BuffList, NewRoleBuffData),
            NewRole = Role#role{m_buff = RB#role_buff{buff_list = NewList}},
            NewRole1 = start_buff_timer(NewRole, NewRoleBuffData),
            {ok, NewRole1};
        #role_buff_data{end_time = EndTime} = RoleBuffData ->
            NewRoleBuffData = RoleBuffData#role_buff_data{end_time = EndTime + Seconds},
            NewList = lists:keyreplace(Group, #role_buff_data.group, BuffList, NewRoleBuffData),
            NewRole = Role#role{m_buff = RB#role_buff{buff_list = NewList}},
            NewRole1 = start_buff_timer(NewRole, NewRoleBuffData),
            {ok, NewRole1}
    end.

to_role_buff_data(BuffData) ->
    #role_buff_data{bid = BuffData#buff_data.bid
        ,group = BuffData#buff_data.group
        ,effect = BuffData#buff_data.effect
        ,end_time = gen_end_time(BuffData#buff_data.seconds)
    }.
gen_end_time(0) -> 0;
gen_end_time(T) -> date:unixtime() + T.

start_buff_timer(Role, []) ->
    Role;
start_buff_timer(Role, [I | T]) ->
    NRole = start_buff_timer(Role, I),
    start_buff_timer(NRole, T);
start_buff_timer(Role, #role_buff_data{end_time = 0}) ->
    Role;
start_buff_timer(Role, #role_buff_data{bid = BuffId, group = Group, end_time = EndTime}) ->
    TimeOut = max(0, EndTime - date:unixtime()) * 1000,
    role_timer:set(#timer{id = {role_buff, Group}, timeout = TimeOut, m = ?MODULE, f = buff_timeout, a = [BuffId]}, Role).

notify_buff_remove(Role, BuffBid) ->
    role:pack_send(Role, 16802, {BuffBid}).

%% @doc 统计buff属性和
sum_buff_attr(0) -> [];
sum_buff_attr(BuffIds) when is_list(BuffIds) ->
    lists:flatten([sum_buff_attr(BuffId) || BuffId <- BuffIds]);
sum_buff_attr({BuffId, N}) ->
    #buff_data{effect = Effect} = buff_data:get_buff(BuffId),
    [{AttrName, Val * N} || {AttrName, Val} <- Effect, attr_data:attr_atom2id(AttrName) =/= 0];
sum_buff_attr(BuffId) ->
    #buff_data{effect = Effect} = buff_data:get_buff(BuffId),
    [{AttrName, Val} || {AttrName, Val} <- Effect, attr_data:attr_atom2id(AttrName) =/= 0].
