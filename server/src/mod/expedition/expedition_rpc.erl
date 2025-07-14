%%----------------------------------------------------
%% 远征
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(expedition_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 基本信息
handle(24400, {}, Role) ->
    expedition:push_base_info(Role),
    {ok, Role};

%% @doc 获取挑战玩家信息
handle(24401, {Id}, Role) ->
    case expedition:get_target_info(Role, Id) of
        {ok, Data} -> {reply, Data};
        {false, Msg} ->
            notice:alert(Msg),
            ok
    end;

%% 领取通关奖励
handle(24402, {Id}, Role) ->
    case expedition:get_ext_reward(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Id}, NRole}
    end;

%% 挑战
handle(24403, {FormationType, PosInfo, HallowsId}, Role) ->
    case expedition:start_combat(Role, FormationType, HallowsId, PosInfo) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 已雇佣伙伴信息
%%handle(24404, {}, Role) ->
%%    expedition_employ:push_self_employ(Role),
%%    ok;

%% 已派出伙伴信息
handle(24405, {}, Role) ->
    expedition_employ:push_self_appoint(Role),
    ok;

%% 获取可雇佣伙伴信息
handle(24406, {}, Role) ->
    expedition_employ:push_can_employ(Role),
    ok;

%% 派出伙伴
handle(24407, {Id}, Role) ->
    case expedition_employ:appoint(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, ?T("派出成功"), Id}, NRole}
    end;

%% 雇佣伙伴
handle(24408, {Rid, SrvId, Id}, Role) ->
    case expedition_employ:employ(Role, {Rid, SrvId}, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole, Msg} ->
            {reply, {?true, Msg}, NRole}
    end;

%% 上阵伙伴信息
handle(24409, {}, Role) ->
    expedition_employ:push_partner_info(Role),
    ok;

%% 远征红点
handle(24410, {}, Role) ->
    expedition:push_red_point(Role),
    ok;

%% 雇佣红点
handle(24411, {}, Role) ->
    expedition_employ:push_red_point(Role),
    ok;

%% 选择难度
handle(24412, {Difficulty}, Role) ->
    case expedition:choose_difficulty(Role, Difficulty) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 请求日志
handle(24415, {GuardId}, Role) ->
    expedition:push_log_info(Role, GuardId),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
