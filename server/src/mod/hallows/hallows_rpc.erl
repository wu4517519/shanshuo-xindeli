%%----------------------------------------------------
%%  圣器协议
%%
%% @author yzq <741287960@qq.com>
%%----------------------------------------------------
-module(hallows_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("hallows.hrl").
-include("var.hrl").

%% 获取圣器系统数据
handle(24100, {}, Role) ->
    hallows:push_base(Role),
    ok;

%% 圣器进阶
handle(24101, {HallowsId, _IsAutoBuy}, Role) ->
    case hallows:step_up(Role, HallowsId, ?false) of
        {false, Msg} ->
            {reply, {?false, Msg, HallowsId}};    %% 返回0 材料不足，消耗不足等强制终止
        {false, Msg, NRole} ->
            NRole2 = partner_lib:ref_formation_attr(NRole, 0),
            {reply, {2, Msg, HallowsId}, NRole2};  %% 返回2 进阶失败，但幸运值提升，客户端保持一键升阶
        {ok, NRole} ->
            NRole2 = partner_lib:ref_formation_attr(NRole, 0),
            {reply, {?true, ?T("进阶成功"), HallowsId}, NRole2} %% 返回1 进阶成功，客户端停止一键升阶
    end;

%% 技能升级
handle(24103, {HallowsId}, Role) ->
    case hallows:skill_lev_up(Role, HallowsId) of
        {false, Msg} ->
            {reply, {?false, Msg, HallowsId}};
        {ok, NRole, _} ->
            NRole2 = partner_lib:ref_formation_attr(NRole, 0),
            {reply, {?true, ?T("升级成功"), HallowsId}, NRole2}
    end;

%% 圣印使用
handle(24104, {HallowsId, Num}, Role) ->
    case hallows:use_seal(Role, HallowsId, Num) of
        {false, Msg} ->
            {reply, {?false, Msg, HallowsId}};
        {ok, NRole} ->
            NRole2 = partner_lib:ref_formation_attr(NRole, 0),
            {reply, {?true, ?T("使用成功"), HallowsId}, NRole2}
    end;

%%%% 领取奖励
%%handle(24106, {HallowsId, RewardId}, Role) ->
%%    case hallows:reward(Role, HallowsId, RewardId) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, HallowsId}};
%%        {ok, NRole} ->
%%            {reply, {?true, ?T("领取成功"), HallowsId}, NRole}
%%    end;
%%
%%handle(24109, {HallowsId}, Role) ->
%%    hallows:push_reward(Role, HallowsId),
%%    ok;

%% 任务信息
handle(24120, {}, Role) ->
    hallows:push_quest(Role),
    ok;

%% 提交任务
handle(24122, {Id}, Role) ->
    case hallows:commit_quest(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 重铸
handle(24123, {HallowsId}, Role) ->
    case hallows:rebirth(Role, HallowsId) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            NRole2 = partner_lib:ref_formation_attr(NRole, 0),
            {reply, {?true, <<>>}, NRole2}
    end;

%% 第一次打开圣器界面
handle(24124, {}, Role) ->
    case role_misc:check_cd(rpc_24124, 10000) of
        false ->
            {reply, {?true}};
        _ ->
            case var:get_var(Role, other, ?var_other_is_first_hallows, ?false) of
                ?false ->
                    NRole = var:set_var(Role, other, ?var_other_is_first_hallows, ?true),
                    {reply, {?true}, NRole};
                _ ->
                    {reply, {?true}}
            end
    end;

%% 获取幻化系统数据
handle(24125, {}, Role) ->
    hallows_look:push_base(Role),
    ok;

%% 任务信息
handle(24128, {}, Role) ->
    hallows_look:push_quest(Role),
    ok;

%% 提交任务
handle(24130, {Id}, Role) ->
    case hallows_look:commit_quest(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 道具解锁任务
handle(24131, {Id}, Role) ->
    case hallows_look:unlock(Role, Id) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 穿戴幻化神器
handle(24132, {LookId, HallowsId, Flag}, Role) ->
    case hallows_look:dress(Role, LookId, HallowsId, Flag) of
        {false, Reason} ->
            {reply, {?false, Reason}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 神器精炼
handle(24135, {HallowsId}, Role) ->
    case hallows_refine:refine(Role, HallowsId) of
        {false, Msg} ->
            {reply, {?false, Msg, HallowsId, 0}};
        {ok, NRole, Lev, Msg} ->
            {reply, {?true, Msg, HallowsId, Lev}, NRole}
    end;

%% 查看神器信息
handle(24136, {RId, SrvId, Type}, Role) ->
    role_view:find(Role, {RId, SrvId}, {hallows, Type}),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
