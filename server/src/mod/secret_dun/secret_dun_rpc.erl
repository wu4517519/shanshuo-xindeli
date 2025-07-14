%%----------------------------------------------------
%%  位面
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(secret_dun_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("secret_dun.hrl").
-include("trigger.hrl").
-include("partner.hrl").

%% 获取基础数据信息
%%handle(23100, {}, Role) ->
%%    secret_dun:push(Role, 23100),
%%    ok;
%%
%%%% 获取格子数据信息
%%handle(23101, {}, Role) ->
%%    secret_dun:push(Role, 23101),
%%    ok;
%%
%%%% 移动进入指定格子
%%handle(23103, {ToIndex}, Role) ->
%%    case secret_dun:moveto(Role, ToIndex) of
%%        ok -> ok;
%%        {false, Reason} ->
%%            {reply, {?false, Reason, ToIndex}};
%%        {ok, NRole} ->
%%            {reply, {?true, <<>>, ToIndex}, NRole}
%%    end;
%%
%%%% 操作指定格子事件
%%handle(23104, {Index, Action, Ext}, Role) ->
%%    case secret_dun_evt:click(Role, Index, Action, Ext) of
%%        {false, Reason} ->
%%            {reply, {?false, Reason, Index, Action}};
%%        {ok, NRole} ->
%%            {reply, {?true, <<>>, Index, Action}, NRole};
%%        ok ->
%%            ok
%%    end;
%%
%%%% 进入副本
%%handle(23105, {Id}, Role = #role{m_secret_dun = #m_secret_dun{dun_floor = DunFloor}}) ->
%%    case secret_dun:enter_dun(Role, Id) of
%%        {ok, NewRole = #role{m_secret_dun = #m_secret_dun{dun_floor = NewDunFloor}}} ->
%%            NewRole1 = role_trigger:fire(#evt_enter_secret_dun{}, NewRole),
%%            {reply, {?true, <<>>, Id, NewDunFloor}, NewRole1};
%%        {false, Reason} ->
%%            {reply, {?false, Reason, Id, DunFloor}};
%%        _ ->
%%            {reply, {?false, ?T("进入失败"), Id, DunFloor}}
%%    end;
%%
%%%% 进入层数
%%handle(23106, {Floor}, Role) ->
%%    case secret_dun:enter_floor(Role, Floor) of
%%        {ok, NewRole} ->
%%            {reply, {?true, <<>>}, NewRole};
%%        {false, Reason} ->
%%            {reply, {?false, Reason}};
%%        _ ->
%%            {reply, {?false, ?T("进入失败")}}
%%    end;
%%
%%%%道具背包信息
%%handle(23112, {}, Role) ->
%%    secret_dun_bag:push(Role, 23112),
%%    ok;
%%
%%%%英雄背包
%%handle(23115, {}, Role) ->
%%    secret_dun:push(Role, 23115),
%%    ok;
%%
%%%%查看租借英雄详细信息
%%handle(23116, {Pos}, Role) ->
%%    secret_dun:push(Role, 23116, Pos),
%%    ok;
%%
%%%%获得首通奖励
%%handle(23117, {DunId}, Role) ->
%%    case secret_dun:get_first_reward(Role, DunId) of
%%        {ok, NewRole} ->
%%            {reply, {?true, <<>>, DunId}, NewRole};
%%        {false, Reason} ->
%%            {reply, {?false, Reason, DunId}};
%%        _ ->
%%            {reply, {?false, ?T("获得首通奖励失败"), DunId}}
%%    end;
%%
%%%%查看buff详细信息
%%handle(23118, {}, Role) ->
%%    secret_dun:push(Role, 23118),
%%    ok;
%%
%%%%计算变阵后总战力
%%handle(23120, {PushIds}, Role) ->
%%    secret_dun:push(Role, 23120, PushIds),
%%    ok;
%%
%%%%保存阵法
%%handle(23121, {FormationType, PosInfo, HallowsId}, Role = #role{m_secret_dun = SecretDun}) ->
%%    case secret_dun:check_formation_pos_info(Role, FormationType, PosInfo, HallowsId) of
%%        {ok, NewPosInfo} ->
%%            NewSecretDun = SecretDun#m_secret_dun{formation = {FormationType, NewPosInfo, HallowsId}},
%%            NewRole = Role#role{m_secret_dun = NewSecretDun},
%%            {reply, {?true, <<>>}, NewRole};
%%        {false, Reason} ->
%%            {reply, {?false, Reason}};
%%        _ ->
%%            {reply, {?false, ?T("保存阵法失败")}}
%%    end;
%%
%%%%请求阵法
%%handle(23122, {}, Role) ->
%%    {FormationType, NewPosInfo, HId} = secret_dun:get_formation(Role),
%%    {reply, {FormationType, NewPosInfo, HId}};
%%
%%%%上报日志
%%handle(23123, {Type}, Role = #role{m_secret_dun = #m_secret_dun{dun_id = DunId}}) ->
%%    case DunId of
%%        0 ->
%%            case Type of
%%                0 ->
%%                    log:save(join, {Role, ?LS("位面探险"), ?LS("第一级界面点击位面征战")});
%%                _ ->
%%                    LogName =
%%                        case secret_dun_data:get_dun_name({Type, 1}) of
%%                            undefined ->
%%                                ?T("极冰雪原");
%%                            Name ->
%%                                Name
%%                        end,
%%                    log:save(join, {Role, ?LS("位面探险"), util:fbin(?LS("第二级界面点击~ts"), [LogName])})
%%            end;
%%        _ ->
%%            ok
%%    end,
%%    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.



