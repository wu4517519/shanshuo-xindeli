%%----------------------------------------------------
%%  神装副本
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(dungeon_heaven_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("var.hrl").

%% 请求章节信息
handle(25200, _Data, Role = #role{id = RoleId, pid = RolePid}) ->
    case var:get_role_var_cluster(RoleId, other, ?var_role_dungeon_heaven_flag, ?false) of
        ?true ->
            var:set_role_var(RoleId, other, ?var_role_dungeon_heaven_flag, ?false),
            role:apply(async, RolePid, {holiday_personal_fire_gift, fire, [first_dungeon_heaven]});
        _ ->
            skip
    end,
    dungeon_heaven_lib:get_all_chapter_info(Role),
    ok;

%% 请求章节关卡信息
handle(25201, {Id}, Role) ->
    dungeon_heaven_lib:get_chapter_info(Role, Id),
    ok;

%% 挑战副本
handle(25205, {Id, OrderId}, Role) ->
    case dungeon_heaven_lib:combat(Role, Id, OrderId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 购买挑战次数
handle(25207, {}, Role) ->
    case dungeon_heaven_lib:buy_count(Role) of
        {false, Msg, Count, BuyCount} ->
            {reply, {?false, Msg, Count, BuyCount}};
        {ok, NRole, Count, BuyCount} ->
            {reply, {?true, <<>>, Count, BuyCount}, NRole}
    end;

%% 扫荡副本
handle(25208, {Id, OrderId}, Role) ->
    case dungeon_heaven_lib:auto_combat(Role, Id, OrderId) of
        {false, Msg, Count} ->
            {reply, {?false, Msg, Count}};
        {ok, NRole, Count} ->
            {reply, {?true, <<>>, Count}, NRole}
    end;

%% 请求神装副本功能阵法
handle(25210, {Type}, Role) ->
    case dungeon_heaven_lib:get_formation_sys(Role, Type) of
        {ok, NRole, L} ->
            {reply, {Type, L}, NRole};
        _ ->
            {reply, {Type, []}}
    end;

%% 设置神装副本功能阵法
handle(25211, {Type, List}, Role) ->
    case dungeon_heaven_lib:set_formation_sys(Role, Type, List) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 领取章节奖励
handle(25215, {ChapterId, AwardId}, Role) ->
    case dungeon_heaven_lib:get_chapter_ward(Role, ChapterId, AwardId) of
        {ok, NRole, AwardList} ->
            {reply, {?true, <<>>, ChapterId, AwardList}, NRole};
        {false, Msg, AwardList} ->
            {reply, {?false, Msg, ChapterId, AwardList}}
    end;

%% 抽奖
handle(25217, {GroupId, Times, Type}, Role) ->
    role:send_buff_begin(),
    case holy_eqm_lottery:draw(Role, GroupId, Times, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 获取日志
handle(25218, {Type, GroupId}, Role) ->
    List = holy_eqm_lottery:get_log(Role, Type, GroupId),
    {reply, {Type, GroupId, List}};

%% 推送基础数据
handle(25219, {}, Role) ->
    holy_eqm_lottery:push_base(Role),
    ok;

%% 获取神装管理基础结构
handle(25220, {}, Role) ->
    holy_eqm_set:push_base(Role),
    ok;

%% 更改方案
handle(25221, {CellId, PartnerId, Name, SetInfo}, Role) ->
    case holy_eqm_set:save(Role, CellId, PartnerId, Name, SetInfo) of
        {ok, NRole} ->
            {reply, {?true, ?T("修改方案成功")}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 购买格子
handle(25223, {}, Role) ->
    case holy_eqm_set:buy_cell(Role) of
        {ok, NRole, Num} ->
            {reply, {?true, ?T("开启成功"), Num}, NRole};
        {false, Msg, Num} ->
            {reply, {?false, Msg, Num}}
    end;

%% 应用方案
handle(25224, {PartnerId, CellId}, Role) ->
    role:send_buff_begin(),
    case holy_eqm_set:apply(Role, CellId, PartnerId) of
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, ?T("装配成功")}, NRole};
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}}
    end;

%% 许愿设置
handle(25230, {GroupId, LuckyIds}, Role) ->
    case holy_eqm_lottery:set_lucky_sprites(Role, GroupId, LuckyIds) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 领取保底礼包
handle(25231, {GroupId, AwardId}, Role) ->
    case holy_eqm_lottery:take_reward(Role, GroupId, AwardId) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 领取保底礼包
handle(25232, {}, Role) ->
    holy_eqm_lottery:push_all_score(Role),
    ok;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.
