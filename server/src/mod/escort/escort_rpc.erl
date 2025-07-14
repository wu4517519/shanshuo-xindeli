%%----------------------------------------------------
%% 护送
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(escort_rpc).
-export([
    handle/3
]).
-include("common.hrl").
-include("role.hrl").
-include("escort.hrl").

%% 护送信息
handle(24000, {RId, SId}, Role) ->
    escort:info(Role, {RId, SId}),
    ok;

%% 刷新护送品质
handle(24001, {Type}, Role) ->
    case escort:ref_quality(Role, Type) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, ?T("刷新成功")}, NRole}
    end;

%% 发起护送（成功推送24000）
handle(24002, {}, Role) ->
    case escort:do(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 快速完成
handle(24003, {}, Role) ->
    case escort:q_finish(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 领取护送奖励
handle(24004, {}, Role) ->
    case escort:reward(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 护送个人数据
handle(24006, {}, Role) ->
    escort:base_info(Role),
    ok;

%% 掠夺信息
handle(24010, {RId, SId}, Role) ->
    case escort:plunder_info(Role, {RId, SId}) of
        {ok, Info} ->
            {reply, Info};
        _Err ->
            ?DEBUG("====~w ~w", [{RId, SId}, _Err]),
            ok
    end;

%% 掠夺
handle(24011, {RId, SId}, Role) ->
    case escort:plunder(Role, {RId, SId}) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 掠夺日志
handle(24013, {Type = 1}, Role) ->
    {reply, {Type, escort_log_mgr:get_log(Role#role.id, #escort_plunder_role.def_logs)}};
handle(24013, {Type}, Role) ->
    {reply, {Type, escort_log_mgr:get_log(Role#role.id, #escort_plunder_role.atk_logs)}};

%% 日志掠夺信息
handle(24014, {RId, SId, LogId, Type}, _Role) ->
    case escort:get_push_log_info({RId, SId}, LogId, Type) of
        {ok, Reply} ->
            {reply, Reply};
        {false, Msg} ->
            notice:alert(Msg),
            ok
    end;

%% 反击
handle(24015, {RId, SId, LogId}, Role) ->
    case escort:atk_back(Role, {RId, SId}, LogId) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 反击求助
handle(24017, {LogId}, Role) ->
    case escort:atk_back_help(Role, LogId) of
        {ok, NRole} ->
            {reply, {?true, ?T("求助发送成功")}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 请求下一批可掠夺数据
handle(24019, {}, Role) ->
    escort:next_list(Role),
    ok;

%% 推送双倍时间开启
handle(24020, {}, Role) ->
    escort:push_is_double(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
