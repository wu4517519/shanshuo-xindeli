%% ---------------------------------------
%% @doc 系统函数
%% @author cayleung@gmail.com
%% @end
%% ---------------------------------------
-module(sys_lib).
-export([
        srv_id/0, srv_full_id/0, is_local/1, server_type/0
        ,role_num/0
        ,send_mail/2, is_dev/0
    ]
).
-include("common.hrl").

%% @spec srv_id() -> binary()
%% @doc 获取服务器id
srv_id() -> 
    case sys_env:get(server_id) of
    Bin when is_binary(Bin) -> Bin;
    L when is_list(L) -> ?l2b(L);
    _ -> exit(bad_server_id)
    end.

srv_full_id() ->
    case sys_env:get(server_full_id) of
    [Bin|_] = FullID when is_binary(Bin) -> FullID;
    [L|_] = FullID when is_list(L) -> [?l2b(X) || X <- FullID];
    _ -> exit(bad_server_full_id)
    end.

%% @spec is_local(SrvId) -> bool()
%% @spec 判断是否为本地srv_id
is_local({_, SrvId}) -> 
    is_local(SrvId);
is_local(<<>>) -> true;
is_local(SrvId) ->
    lists:member(SrvId, srv_full_id()).

%% @spec server_type() -> center | zone
%% @doc 服务器类型（废弃
server_type() ->
    sys_env:get(server_type).

%% @spec role_num() -> integer()
%% @doc 获取当前节点的角色数
role_num() ->
    ets:info(role_online, size).

%% @spec acceptor_count() -> int()
%% @doc 当前接入进程数量
send_mail(Title, Content) ->
    Cmd = util:format(
        "sendEmail -f sendmailtoqq@163.com -t receivetomail@163.com -s smtp.163.com -xu sendmailtoqq -xp wei1987"
        " -u \"~s\" -m \"~s\"", [Title, Content]
    ),
    os:cmd(binary_to_list(Cmd)).

is_dev() ->
    case get('is_dev') of
    undefined -> 
        IS = sys_env:get(server_key) == "abc",
        put('is_dev', IS),
        IS;
    Bool -> Bool
    end.
