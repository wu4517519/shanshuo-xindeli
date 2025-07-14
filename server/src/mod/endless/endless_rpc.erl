%%----------------------------------------------------
%%  无尽试炼
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(endless_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("endless.hrl").

%% 推送基本信息
handle(23900, {}, Role) ->
    endless:push_base_info(Role),
    ok;

%% 挑战无尽试炼
handle(23901, {Type, FormationType, PosInfo, HallowsId}, Role) ->
    case endless:start_combat(Role, Type, FormationType, PosInfo, HallowsId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole}
    end;

%% 战斗信息
handle(23902, {}, Role) ->
    endless:push_combat_info(Role),
    ok;

%% 通关奖励展示
handle(23903, {Type}, Role) ->
    endless:push_ext_reward(Role, Type),
    ok;

%% 领取通关奖励
handle(23904, {Id, Type}, Role) ->
    case endless:get_ext_reward(Role, Id, Type) of
        {false, Reason} ->
            {reply, {?false, Reason, Type}};
        {ok, NRole} ->
            {reply, {?true, <<>>, Type}, NRole}
    end;

%% 已派出伙伴信息
handle(23905, {}, Role) ->
    endless_employ:push_self_appoint(Role),
    ok;

%% 已雇佣伙伴信息
handle(23906, {}, Role) ->
    endless_employ:push_self_employ(Role),
    ok;

%% 获取可雇佣伙伴信息
handle(23907, {}, Role) ->
    {reply, {endless_employ:list(Role)}};

%% 派出伙伴
handle(23908, {Id}, Role) ->
    case endless_employ:appoint(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason, Id}};
        {ok, NRole} ->
            {reply, {?true, ?T("派出成功"), Id}, NRole}
    end;

%% 雇佣伙伴
handle(23909, {Rid, SrvId, Id, Flag}, Role) ->
    case endless_employ:employ(Role, {Rid, SrvId}, Id, Flag) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole, Msg} ->
            endless:push_base_info(NRole),
            {reply, {?true, Msg}, NRole}
    end;

%% 可选BUFF列表
handle(23910, {}, Role) ->
    endless:push_select_buff_list(Role),
    ok;

%% 派出伙伴
handle(23911, {Id}, Role) ->
    case endless:select(Role, Id) of
        {false, Reason} ->
            {reply, {?true, Reason}};
        ok ->
            ok
    end;

%% 是否有可领取的首通奖励
handle(23912, {}, Role) ->
    endless:push(Role, 23912),
    ok;

%% 查看排行榜
handle(23913, {Type}, Role) ->
    endless:push(Role, 23913, Type),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
