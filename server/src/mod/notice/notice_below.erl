%%%-------------------------------------------------------------------
%% 通用提示处理
%%% @author whjing2012
%%%-------------------------------------------------------------------
-module(notice_below).
-export([
         send/1,
         send/2,
         send/4,
         send_challenge/2,
         send_private/2,
         send_mention/2,
         confirm/2,
         reply/4
    ]
).
-include("common.hrl").
-include("role.hrl").

%% @spec send(Label)->void
%% Label 在notice_data里面
%% 发送屏幕下方提示,无参数
send(Label) ->
    Type = notice_data:get_type(Label),
    role:pack_send(16800, {Type, [], [], 0}).

%% @spec send(MixSendId,Label,Args)->void
%% Label 在notice_data里面
%% Args = [int()...]
%% MixSendId = Rid | ConnPid
%% 发送屏幕下方提示,无参数
send(MixSendId, Label) ->
    send(MixSendId, Label, [], []).
send(MixSendId, Label, IntL, StrL) ->
    Type = notice_data:get_type(Label),
    role:pack_send(MixSendId, 16800, {Type, IntL, StrL, 0}).

%% @spec send_challenge(MixSendId,{RoleId, RoleSrvId, RName})->void
%% Label 在notice_data里面
%% MixSendId = Rid | ConnPid
%% 发送屏幕下方提示,挑战用
send_challenge(MixSendId, {RoleId, RoleSrvId, RName, Lev, FaceId}) ->
    Type = notice_data:get_type(challenge),
    IntData = [{1, RoleId}, {2, Lev}, {3, FaceId}],
    StringData = [{1, RoleSrvId}, {2, RName}],
    role:pack_send(MixSendId, 16800, {Type, IntData, StringData, 0}).

%% @spec send_challenge(MixSendId,{RoleId, RoleSrvId, FaceId})->void
%% Label 在notice_data里面
%% MixSendId = Rid | ConnPid
%% 发送屏幕下方提示,私聊用
send_private(ToRid, {RoleId, RoleSrvId, RoleName, Career}) ->
    Type = notice_data:get_type(private_chat),
    IntData = [{1, RoleId}, {2, Career}],
    StringData = [{1, RoleSrvId}, {2, RoleName}],
    role:pack_send(ToRid, 16800, {Type, IntData, StringData, 0}).

%% @spec send_mention(MixSendId,{RoleId, RoleSrvId, RoleName, Channel, SayMsg})->void
%% Label 在notice_data里面
%% MixSendId = Rid | ConnPid
%% 发送屏幕气泡提示，艾特用
send_mention(ToRid, {RoleId, RoleSrvId, RoleName, Channel, SayMsg}) ->
    Type = notice_data:get_type(mention),
    IntData = [{1, RoleId}, {2, Channel}],
    StringData = [{1, RoleSrvId}, {2, RoleName}, {3, SayMsg}],
    role:pack_send(ToRid, 16800, {Type, IntData, StringData, 0}).

%% @doc 通用确认提示
%% notice_below:confirm(Role, {100, {fun(R, RetInt, RetStr) -> ok end}, [], []).
-spec confirm(pid() | role_id() | #role{}, tuple()) -> ok.
confirm(RolePid, Data) when is_pid(RolePid) ->
    role:apply(async, RolePid, {?MODULE, confirm, [Data]});
confirm({Rid,SrvId}, Data) ->
    role_lib:cast(by_id, {Rid, SrvId}, {?MODULE, confirm, [Data]});
confirm(#role{}, {Type, Mfa}) ->
    confirm(#role{}, {Type, Mfa, [], [], 0});
confirm(#role{}, {Type, Mfa, IntL, StrL}) ->
    confirm(#role{}, {Type, Mfa, IntL, StrL, 0});
confirm(#role{}, {Type, Mfa, IntL, StrL, TimeOut}) when is_tuple(Mfa) ->
    Idx = util:get(confirm_idx, 1),
    put(confirm_idx, Idx + 1),
    erase({confirm_info, Idx - 50}),
    put({confirm_info, Idx}, {TimeOut, Mfa}),
    role:pack_send(16800, {Type, IntL, StrL, Idx}),
    ok.

%% @doc 通用提示回复
-spec reply(#role{}, pos_integer(), Val::non_neg_integer(), Str::bitstring()) -> ok | {ok, #role{}}.
reply(Role, Idx, Val, Str) ->
    Now = date:unixtime(),
    Rtn = case erase({confirm_info, Idx}) of
        {To,_} when To > 0 andalso Now > To -> {false, ?T("回复已过期")};
        {_,{Fun}} -> erlang:apply(Fun, [Role, Val, Str]);
        {_, {Fun, Args}} -> erlang:apply(Fun, [Role, Val, Str | Args]);
        {_, {Mod, Fun, Args}} -> erlang:apply(Mod, Fun, [Role, Val, Str | Args]);
        _ -> {false, ?T("回复已失效")}
    end,
    case Rtn of
        ok -> ok;
        {ok, NRole} -> {ok, NRole};
        {false, Reason} ->
            notice:alert(Role, Reason),
            ok;
        _Err ->
            ?ERR("角色[~ts]处理通用提示时出错:~w", [Role#role.name, _Err]),
            ok
    end.
