%%----------------------------------------------------
%%  年兽
%%
%% @author linguohui
%%----------------------------------------------------
-module(holiday_nian_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").

%% 获取基础数据信息
handle(28200, {}, Role) ->
    holiday_nian:push(Role, 28200),
    ok;

%% 获取格子信息
handle(28201, {}, Role) ->
    holiday_nian:push(Role, 28201),
    ok;

%% 移动进入指定格子
handle(28202, {ToIndex}, Role) ->
    case holiday_nian:moveto(Role, ToIndex) of
        ok ->
            ok;
        {ok, NRole} ->
            {reply, {?true, <<>>, ToIndex}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, ToIndex}};
        _ ->
            {reply, {?false, ?T("进入格子失败"), ToIndex}}
    end;

%% 操作指定格子事件
handle(28203, {Index, Action, Ext}, Role) ->
    role:send_buff_begin(),
    case holiday_nian_evt:click(Role, Index, Action, Ext) of
        ok ->
            role:send_buff_flush(),
            ok;
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>, Index, Action}, NRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, Index, Action}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("操作格子失败"), Index, Action}}
    end;

%% 进入地图
handle(28204, {}, Role) ->
    case holiday_nian:enter_map(Role) of
        {ok, NewRole, Flag} ->
            {ok, NRole} = holiday_nian:check_gold_num(NewRole),
            {reply, {?true, <<>>, Flag}, NRole};
        {false, Reason} ->
            {reply, {?false, Reason, ?false}};
        _ ->
            {reply, {?false, ?T("进入失败"), ?false}}
    end;

%% 背包信息
handle(28206, {}, Role) ->
    holiday_nian_bag:push(Role, 28206),
    ok;

%% 提交贡品
handle(28211, {Num}, Role) ->
    role:send_buff_begin(),
    case holiday_nian:commit_tribute(Role, Num) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("提交失败")}}
    end;

%% 购买年兽挑战次数
handle(28212, {Type}, Role) ->
    role:send_buff_begin(),
    case holiday_nian:buy_monster_time(Role, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("购买失败")}}
    end;

%%获得年兽排行榜
handle(28213, {Type, Flag}, Role) ->
    holiday_nian:push(Role, 28213, {Type, Flag}),
    ok;

%% 集字兑换
handle(28216, {Id, Num}, Role) ->
    role:send_buff_begin(),
    case holiday_nian:collection(Role, Id, Num) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}};
        _ ->
            role:send_buff_clean(),
            {reply, {?false, ?T("兑换失败")}}
    end;

%%集字兑换界面
handle(28217, {}, Role) ->
    holiday_nian:push(Role, 28217),
    ok;

%%保存年兽表情
handle(28219, {List}, Role) ->
    case holiday_nian:save_face(Role, List) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}};
        _ ->
            {reply, {?false, ?T("保存失败")}}
    end;

%%个人年兽表情
handle(28220, {}, Role) ->
    holiday_nian:push(Role, 28220),
    ok;

%%使用烟花
handle(28221, {}, Role) ->
    case role_misc:check_cd(rpc_28221, 2000) of
        true ->
            role:send_buff_begin(),
            case holiday_nian:fireworks(Role) of
                {ok, NewRole, RewardList} ->
                    role:send_buff_flush(),
                    {reply, {?true, <<>>, RewardList}, NewRole};
                {false, Reason} ->
                    role:send_buff_clean(),
                    {reply, {?false, Reason, []}};
                _ ->
                    role:send_buff_clean(),
                    {reply, {?false, ?T("放烟花失败"), []}}
            end;
        _ ->
            {reply, {?false, ?T("请稍等几秒钟"), []}}
    end;

%%交互玩家数据
handle(28222, {}, Role) ->
    holiday_nian:push(Role, 28222),
    ok;

%%是否有红包事件
handle(28223, {}, Role) ->
    holiday_nian:push(Role, 28223),
    ok;

%%是否可挑战大年兽
handle(28224, {}, Role) ->
    holiday_nian:push(Role, 28224),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
