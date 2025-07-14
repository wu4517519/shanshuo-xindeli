%%----------------------------------------------------
%%  精灵系统
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(sprite_rpc).
-export([handle/3]).

-include("common.hrl").
-include("role.hrl").
-include("sprite.hrl").

%% 请求精灵孵化信息
handle(26500, {}, Role) ->
    sprite_hatch:info(Role),
    ok;

%%%% 孵化器升级
%%handle(26502, {Id}, Role) ->
%%    case check_open(Role) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, Id, 0}};
%%        _ ->
%%            case sprite_hatch:lev_up(Role, Id) of
%%                {ok, NRole, Lev} ->
%%                    {reply, {?true, <<>>, Id, Lev}, NRole};
%%                {false, Msg} ->
%%                    {reply, {?false, Msg, Id, 0}}
%%            end
%%    end;

%% 开始孵化
handle(26503, {Id, ItemId}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, Id}};
        _ ->
            case sprite_hatch:sprite_hatch_start(Role, Id, ItemId) of
                {ok, NRole} ->
                    {reply, {?true, <<>>, Id}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg, Id}}
            end
    end;

%%%% 加速孵化
%%handle(26504, {Id, ItemId, ItemNum, Type}, Role) when ItemNum > 0 ->
%%    case check_open(Role) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, Id}};
%%        _ ->
%%            case sprite_hatch:sprite_hatch_expedite(Role, Id, ItemId, ItemNum, Type) of
%%                {ok, NRole} ->
%%                    {reply, {?true, <<>>, Id}, NRole};
%%                {false, Msg} ->
%%                    {reply, {?false, Msg, Id}}
%%            end
%%    end;

%%%% 终止孵化
%%handle(26505, {Id}, Role) ->
%%    case check_open(Role) of
%%        {false, Msg} ->
%%            {reply, {?false, Msg, Id}};
%%        _ ->
%%            case sprite_hatch:sprite_hatch_stop(Role, Id) of
%%                {ok, NRole} ->
%%                    {reply, {?true, <<>>, Id}, NRole};
%%                {false, Msg} ->
%%                    {reply, {?false, Msg, Id}}
%%            end
%%    end;

%% 领取孵化奖励
handle(26506, {Id}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, Id, []}};
        _ ->
            case sprite_hatch:sprite_hatch_finish(Role, Id) of
                {ok, NRole, Awards} ->
                    {reply, {?true, <<>>, Id, Awards}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg, Id, []}}
            end
    end;

%% 购买精灵道具
handle(26507, {Type, ItemBid, Num}, Role) when Num > 0 ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, ItemBid, 0}};
        _ ->
            case sprite_hatch:sprite_hatch_buy_item(Role, Type, ItemBid, Num) of
                {ok, NRole, Count} ->
                    {reply, {?true, <<>>, ItemBid, Count}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg, ItemBid, 0}}
            end
    end;

%% 精灵合成
handle(26508, {Bid, Num, Pos}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            case sprite_hatch:sprite_compound(Role, Bid, Num, Pos) of
                {ok, NRole} ->
                    {reply, {?true, <<>>}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg}}
            end
    end;

%% 请求精灵图鉴
handle(26509, {}, Role) ->
    sprite_hatch:handbook_info(Role),
    ok;

%% 请求精灵古树信息
handle(26510, {}, Role) ->
    sprite_tree:info(Role),
    ok;

%% 精灵古树升级
handle(26511, {}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            case sprite_tree:lev_up(Role) of
                {ok, NRole} ->
                    role_robot:sync_role(NRole),
                    {reply, {?true, <<>>}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg}}
            end
    end;

%% 精灵古树进阶
handle(26512, {}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            case sprite_tree:break(Role) of
                {ok, NRole} ->
                    role_robot:sync_role(NRole),
                    {reply, {?true, <<>>}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg}}
            end
    end;

%% 古树布置精灵
handle(26513, {Pos, ItemBid}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        _ ->
            case sprite_tree:set_sprite(Role, Pos, ItemBid) of
                {ok, NRole} ->
                    role_robot:sync_role(NRole),
                    {reply, {?true, <<>>}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg}}
            end
    end;

%% 古树布置精灵
handle(26514, {PosInfo}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, []}};
        _ ->
            case sprite_tree:set_sprite(Role, PosInfo) of
                {ok, NRole} ->
                    role_robot:sync_role(NRole),
                    {reply, {?true, ?T("保存古树技能成功"), PosInfo}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg, PosInfo}}
            end
    end;

%% 推送精灵抽奖活动基础数据
handle(26521, {}, Role) ->
    holiday_sprite_lottery:push_base(Role),
    ok;

%% 活动召唤
handle(26522, {Times, Type}, Role) ->
    role:send_buff_begin(),
    case holiday_sprite_lottery:draw(Role, Times, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 领取礼包
handle(26523, {Id}, Role) ->
    role:send_buff_begin(),
    case holiday_sprite_lottery:take_reward(Role, Id) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 精灵合成
handle(26530, {Bid}, Role) ->
    case sprite_hatch:sprite_holiday_decompound(Role, Bid) of
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole};
        {false, Msg} ->
            {reply, {?false, Msg}}
    end;

%% 精灵孵化器激活
handle(26535, {Id}, Role) ->
    case check_open(Role) of
        {false, Msg} ->
            {reply, {?false, Msg, Id}};
        _ ->
            case sprite_hatch:sprite_hatch_open(Role, Id) of
                {ok, NRole} ->
                    {reply, {?true, <<>>, Id}, NRole};
                {false, Msg} ->
                    {reply, {?false, Msg, Id}}
            end
    end;

%% 推送精灵抽奖基础数据
handle(26550, {}, Role) ->
    sprite_lottery:push_base(Role),
    ok;

%% 活动召唤
handle(26551, {Times, Type}, Role) ->
    role:send_buff_begin(),
    case sprite_lottery:draw(Role, Times, Type) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {ok, NewRole};
        {false, Msg} ->
            role:send_buff_clean(),
            notice:alert(Role, Msg),
            ok
    end;

%% 领取礼包
handle(26552, {Id}, Role) ->
    role:send_buff_begin(),
    case sprite_lottery:take_reward(Role, Id) of
        {false, Msg} ->
            role:send_buff_clean(),
            {reply, {?false, Msg}};
        {ok, NRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NRole}
    end;

%% 设置幸运精灵
handle(26554, {LuckyIds}, Role) ->
    case sprite_lottery:set_lucky_sprites(Role, LuckyIds) of
        {false, Msg} ->
            {reply, {?false, Msg}};
        {ok, NRole} ->
            {reply, {?true, <<>>}, NRole}
    end;

%% 精灵布阵信息
handle(26555, {Type}, Role) ->
    sprite_formation:get_sprite_formation(Role, Type),
    ok;

%% 精灵方案信息
handle(26556, {}, Role) ->
    sprite_formation:push(Role, 26556),
    ok;

%% 精灵方案保存
handle(26557, {Id, Info, Type, Team}, Role) ->
    case sprite_formation:save_plan(Role, {Id, Info, Type, Team}) of
        {ok, NewRole} ->
            {reply, {?true, ?T("方案保存成功")}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 精灵方案名字修改
handle(26558, {Id, Name}, Role) ->
    case sprite_formation:save_name(Role, {Id, Name}) of
        {ok, NewRole} ->
            {reply, {?true, ?T("方案保存成功")}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;


%% 精灵布阵自主保存
handle(26560, {Type, Team, Info, Flag}, Role) ->
    case sprite_formation:save_sprites(Role, {Type, Team, Info}) of
        {ok, NewRole} ->
            role_robot:sync_role(NewRole),
            Msg = util:if_true(Flag =:= ?true, ?T("保存精灵阵容成功"), <<>>),
            {reply, {?true, Msg, Type, Team}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason, Type, Team}}
    end;

%% 精灵布阵使用方案保存
handle(26561, {Type, Team, Id}, Role) ->
    role:send_buff_begin(),
    case sprite_formation:save_sprites_by_plan(Role, {Type, Team, Id}) of
        {ok, NewRole} ->
            role_robot:sync_role(NewRole),
            role:send_buff_flush(),
            {reply, {?true, ?T("方案装配成功"), Type, Team}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason, Type, Team}}
    end;

%% 购买精灵方案
handle(26562, {Id}, Role) ->
    role:send_buff_begin(),
    case sprite_formation:buy_plan(Role, Id) of
        {ok, NewRole} ->
            role:send_buff_flush(),
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            role:send_buff_clean(),
            {reply, {?false, Reason}}
    end;

%% 消耗精灵时是否需要弹提示框
handle(26563, {Bid, Num}, Role) ->
    case sprite_formation:judge_panel(Role, Bid, Num) of
        {ok, Type, Id, Name} ->
            {reply, {?true, Type, Id, Name}};
        _ ->
            {reply, {?false, 0, 0, <<>>}}
    end;

%% 多队伍保存精灵布阵队伍顺序调整（跨服竞技场、巅峰冠军赛）
handle(26564, {Type, SortList}, Role) ->
    case sprite_formation:change_team_sort(Role, Type, SortList) of
        {ok, NewRole} ->
            {reply, {?true, <<>>}, NewRole};
        {false, Reason} ->
            {reply, {?false, Reason}}
    end;

%% 容错匹配
handle(_Cmd, _Data, _Role) ->
    ?DEBUG("模块[~w]收到无效的RPC调用[~w]: ~w", [?MODULE, _Cmd, _Data]),
    {error, unknow_command}.

check_open(#role{lev = Lev}) ->
    NeedLev = ?sprite_open_lev,
    case Lev >= NeedLev of
        false ->
            {false, util:fbin(?T("~w级开启精灵系统"), [NeedLev])};
        _ -> ok
    end.