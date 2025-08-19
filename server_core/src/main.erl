%%----------------------------------------------------
%% 启动器
%% 
%% @author yeahoo2000@gmail.com
%% @end
%%----------------------------------------------------
-module(main).
-behaviour(application).
-export([
        start/0
        ,start/2
        ,stop/0
        ,stop/1
        ,stop_from_shell/0
        ,hotswap_from_shell/0
    ]
).
-define(APPS, [crypto, inets, emysql, main]).
%% -define(APPS, [crypto, inets, asn1, public_key, ssl, emysql, main]).
-include("common.hrl").

%%----------------------------------------------------
%% 对外接口
%%----------------------------------------------------

%% @doc 启动系统
-spec start() -> ok.
start() ->
    start_applications(?APPS).

%% @doc 启动系统
-spec start(term(), list()) -> {ok, pid()} | {ok, pid(), term()} | {error, term()}.
start(_, _) ->
    io:setopts([{encoding,unicode}]),
    case init:get_plain_arguments() of
        [Type] -> sup_node:start_link(list_to_atom(Type));
        _ -> {error, args_error}
    end.

%% @doc 从shell执行关机操作
-spec stop_from_shell() -> ok.
stop_from_shell() ->
    [M] = init:get_plain_arguments(),
    Node = list_to_atom(M),
    case net_adm:ping(Node) of
        pang -> io:format("-------------no pang ~p~n",[M]);
%%            ?INFO("无法访问节点[~s]，关闭操作失败", [M]);
        pong ->
            case rpc:call(Node, main, stop, [], 300000) of
                ok -> ignore;
                Err ->io:format("-----stop_from_shell ~p~n",[{M, Err}])
%%                    ?ERR("关闭节点[~s]时发生异常: ~w", [M, Err])
            end
    end,
    util:sleep(1000),
    init:stop().

%% @doc 从shell执行热更新
-spec hotswap_from_shell() -> ok.
hotswap_from_shell() ->
    [M] = init:get_plain_arguments(),
    Node = list_to_atom(M),
    case net_adm:ping(Node) of
        pang -> io:format("-------------no pang ~p~n",[M]);
%%            ?INFO("无法访问节点[~s]，热更新操作失败", [M]);
        pong ->
            case rpc:call(Node, dev, u, [], 120000) of
                ok -> ignore;
                Err -> io:format("----hotswap_from_shell---- ~p~n",[{M, Err}])
%%                    ?ERR("热列新节点[~s]时发生异常: ~w", [M, Err])
            end
    end,
    util:sleep(1000),
    init:stop().

%% @doc 关闭服务器
-spec stop() -> any().
stop() ->
    io:format("------start------stop ~p~n",[node()]),
%%    ?INFO("节点[~s]正在关闭...", [node()]),
    try
        stop_applications(?APPS)
%%        ?INFO("节点[~s]已经关闭.", [node()])
    catch
        T:X ->
            io:format("-----error------stop ~p~n",[{node(), T, X}]),
%%            ?ERR("节点[~s]关闭时发生异常[~w]: ~w", [node(), T, X]),
            {error, X}
    end,
    init:stop().

-spec stop(term()) -> ok.
stop(_State) ->
    %% erlang:halt(0,[{flush,false}]),
    ok.

%%----------------------------------------------------
%% 私有函数
%%----------------------------------------------------

%% @doc 按次序启动app
start_applications(Apps) ->
    manage_applications(
        fun lists:foldl/3,
        fun application:start/1,
        fun application:stop/1,
        already_started,
        cannot_start_application,
        Apps
    ).

%% @doc 按启动时相反的次序关闭app
stop_applications(Apps) ->
    manage_applications(
        fun lists:foldr/3,
        fun application:stop/1,
        fun application:start/1,
        not_started,
        cannot_stop_application,
        Apps
    ).

manage_applications(Iterate, Do, Undo, SkipError, ErrorTag, Apps) ->
    F = fun(App, Acc) ->
            case Do(App) of
                ok -> [App | Acc];
                {error, {SkipError, _}} -> Acc;
                {error, Reason} ->
                    lists:foreach(Undo, Acc),
                    throw({error, {ErrorTag, App, Reason}})
            end
    end,
    Iterate(F, [], Apps),
    ok.
