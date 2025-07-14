%%----------------------------------------------------
%%  邀请码RPC
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(invite_code_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("invite_code.hrl").

%% @doc 获取邀请码
handle(19800, {}, Role) ->
    ?DEBUG("cli_req_19800", []),
    {reply, {invite_code:get_code(Role)}};

%% 绑定邀请码
handle(19801, {Code}, Role) when Code > 10000 ->
    case invite_code:bind_code(Role, Code) of 
        {ok, NRole} ->
            {ok, NRole};
        {false, Ret, Reason} ->
            {reply, {Ret, Reason}};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;
handle(19801, _, _Role) ->
    {reply, {?false, ?T("错误的邀请码")}};

%% 请求邀请列表
handle(19802, {}, Role) ->
    invite_code:push_list(Role),
    ok;

%% 获取奖励情况
handle(19804, {}, Role) ->
    invite_code:push_reward(Role),
    ok;

%% 领取奖励
handle(19805, {Id}, Role) ->
    case invite_code:get_reward(Role, Id) of 
        {false, Reason} ->
            {reply, {?false, Reason, Id, 0, 0}};
        {ok, NRole, Num, Had} ->
            {reply, {?true, <<>>, Id, Num, Had}, NRole}
    end;

%% 是否查看过邀请码
handle(19806, {}, #role{id = RoleId}) ->
    Status = 
    case ets:member(invite_code_role, RoleId) of 
        true -> ?true;
        _ -> ?false 
    end,
    {reply, {Status}};

handle(19807, {}, Role) ->
    invite_code:push_bind_role(Role),
    ok;

%% 绑定邀请码
handle(19810, {Code}, Role) when Code > 10000 ->
    case invite_code_return:bind_code(Role, Code) of
        {ok, NRole} ->
            {reply, {?true, ?T("绑定成功")}, NRole};
        {false, Ret, Reason} ->
            {reply, {Ret, Reason}};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;
handle(19810, _, _Role) ->
    {reply, {?false, ?T("错误的邀请码")}};

handle(19811, {}, Role) ->
    invite_code_return:push_reward(Role),
    ok;

%% 领取奖励
handle(19812, {Id}, Role) ->
    case invite_code_return:get_reward(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Id, 0, 0}};
        {ok, NRole, Num, Had} ->
            {reply, {?true, <<>>, Id, Num, Had}, NRole}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
