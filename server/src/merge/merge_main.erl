%%----------------------------------------------------
%% @doc 合服主程序
%% 
%% @author yqhuang(QQ:19123767)
%% @end
%%----------------------------------------------------
-module(merge_main).

-behaviour(application).

-export([
        start/0
        ,start/2
        ,stop/0
        ,stop/1
    ]
).

-include("common.hrl").
-include("merge.hrl").


-define(APPS, [crypto, emysql, merge_main]).

%%----------------------------------------------------
%% 接口
%%----------------------------------------------------
start() ->
    lager:start(),
    start_applications(?APPS).

%%----------------------------------------------------
%% application函数 
%%----------------------------------------------------
start(_Type, _Args) ->
    error_logger:logfile({open, lists:concat(["error_merge", node(), ".log"])}),
    merge_db:init(),
    merge_sup:start_link().

stop() ->
    ?INFO("节点[~s]正在关闭...", [node()]),
    try
        stop_applications(?APPS),
        ?INFO("节点[~s]已经关闭.", [node()])
    catch
        T:X ->
            ?ERR("节点[~s]关闭时发生异常[~w]: ~w", [node(), T, X]),
            {error, X}
    end,
    init:stop().

stop(_State) ->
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

