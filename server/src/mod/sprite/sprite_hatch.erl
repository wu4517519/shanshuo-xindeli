%%----------------------------------------------------
%% 精灵孵化
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(sprite_hatch).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,apply_timer/2
    ,lev_up/2
    ,sprite_hatch_start/3
    ,sprite_hatch_expedite/5
    ,sprite_hatch_stop/2
    ,sprite_hatch_finish/2
    ,sprite_hatch_buy_item/4
    ,sprite_compound/4
    ,sprite_hatch_open/2

    ,sprite_holiday_decompound/2

    ,info/1
    ,handbook_info/1
    ,fire/1
    ,fire_HandBook/2
    ,check_open/2
]).
-export([
    gm_del_do_point/3
    ,gm_ref_baodi/1
    ,gm_open_egg/6
]).
-include("common.hrl").
-include("role.hrl").
-include("sprite.hrl").
-include("timer.hrl").
-include("vip.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("item.hrl").
-include("privilege.hrl").
-include("login.hrl").
-include("trigger.hrl").
-include("holiday.hrl").
-include("var.hrl").
-include("package.hrl").

%%%%%%%%%%%%%%%%%%%% GM方法
%% @doc gm：开启精灵蛋
gm_open_egg(_Role, _DoId, Num, DoNum, Msg, Eggs) when Num < DoNum ->
    Fun = fun({Quality, QNum}, Acc) ->
        MsgList = util:fbin(?T("品质:~w  数量:~w \n"), [Quality, QNum]),
        <<Acc/binary, MsgList/binary>>
    end,
    Msg2 = lists:foldl(Fun, ?T("总计：\n"), lists:keysort(1, Eggs)),
    {Msg, Msg2};
gm_open_egg(Role, DoId, Num, DoNum, AllMsg, Eggs) ->
    case gm_open_egg(Role, DoId) of
        {ok, NewRole, Items, IsBaodi, BaodiCount} ->
            MsgList = util:fbin(?T("第~w次开启成功：奖励列表=~w, 是否保底=~w, 当前保底次数=~w \n"), [DoNum, Items, IsBaodi, BaodiCount]),
            AMsg2 = <<AllMsg/binary, MsgList/binary>>,
            Fun = fun({BaseId, _}, Acc) ->
                case item_data:get(BaseId) of
                    #item_base{type = ?item_type_sprite, quality = Q} -> [{Q, 1} | Acc];
                    _ -> Acc
                end
            end,
            AddEggs = lists:foldl(Fun, [], Items),
            gm_open_egg(NewRole, DoId, Num, DoNum + 1, AMsg2, item_lib:merge(Eggs, AddEggs));
        {false, Msg} ->
            MsgList = case DoNum == 1 of
                          true -> util:fbin(?T("\n第~w次开启失败：~ts\n"), [DoNum, Msg]);
                          _ -> util:fbin(?T("第~w次开启失败：~ts\n"), [DoNum, Msg])
                      end,
            AMsg2 = <<AllMsg/binary, MsgList/binary>>,
            gm_open_egg(Role, DoId, Num, DoNum + 1, AMsg2, Eggs)
    end.
gm_open_egg(Role = #role{m_sprite_hatch = MS = #m_sprite_hatch{baodi_info = BaodiInfo}}, DoId) ->
    BaodiCount = sprite_data:get_baodi_count(DoId),
    DoBaodiCount = list_util:keyfind(DoId, BaodiInfo, 0),
    case sprite_data:get_hatch_award(DoId) of
        {DropId1, BaodiDropIds, DropId2, Award} ->
            IsBaodi = DoBaodiCount >= BaodiCount andalso BaodiCount > 0,
            DropIds = case IsBaodi of
                          true -> BaodiDropIds ++ DropId2;
                          _ -> DropId1 ++ DropId2
                      end,
            Items1 =
                case drop_lib:common_drop(Role, DropIds) of
                    [{_, DropItems, _, _}] -> [{Bid,Val} || {Bid,_,Val} <- DropItems];
                    _ -> []
                end,
            Items = item_lib:merge(Award, Items1),
            Gain = format:val_to_gain(Items, sprite_hatch_finish),
            case role_gain:do(Role, Gain) of
                {ok, NRole} ->
                    NewBaodiInfo = calc_baodi(BaodiInfo, DoId, Items1, IsBaodi, BaodiCount, DoBaodiCount),
                    NewRole = NRole#role{m_sprite_hatch = MS#m_sprite_hatch{baodi_info = NewBaodiInfo}},
                    {ok, NewRole, Items, IsBaodi, list_util:keyfind(DoId, NewBaodiInfo, 0)};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.
%% @doc gm：减少精灵孵化点
gm_del_do_point(Role = #role{m_sprite_hatch = MS = #m_sprite_hatch{list = List}}, Id, DelPiont) ->
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        S = #sprite_hatch{state = ?sprite_hatch_state_do, lev = Lev, need_point = NeedPiont, do_point = DoPoint} ->
            NewDoPoint = DoPoint + DelPiont,
            NewS =
                case NeedPiont =< NewDoPoint of
                    true -> S#sprite_hatch{state = ?sprite_hatch_state_finish, do_point = NeedPiont};
                    _ -> S#sprite_hatch{do_point = NewDoPoint}
                end,
            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
            NewRole = Role#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList}},
            TimeOut = sprite_data:get_need_time(Lev),
            NewRole2 = set_timer(NewRole, NewS, TimeOut),
            update_hatch([NewS]),
            NewRole3 = role_trigger:fire([#evt_sprite_hatch_expedite{}], NewRole2),
            {ok, NewRole3};
        _ ->
            {false, ?T("该孵化器未开始孵化")}
    end.
%% @doc gm：重置精灵保底数据
gm_ref_baodi(Role = #role{m_sprite_hatch = MS}) ->
    {ok, Role#role{m_sprite_hatch = MS#m_sprite_hatch{baodi_info = []}}}.

%% @doc 初始化
init() ->
    List = [init_sprite_hatch(Id) || Id <- sprite_data:get_hatch_ids()],
    #m_sprite_hatch{list = List}.
init_sprite_hatch(Id) ->
    #sprite_hatch{id = Id}.

%% @doc 登录
-spec login(#role{}) -> {ok, #role{}}.
login(RoleT) ->
    % 计算出新增的灵窝
    RoleT1 = do_mail(RoleT),
    Role = add_new(RoleT1),

    {Role1 = #role{m_sprite_hatch = #m_sprite_hatch{list = List}}, _} = chekc_open(Role),
    Now = date:unixtime(),
    Fun = fun(S = #sprite_hatch{id = Id, need_point = NeedPiont, state = State, all_end_time = AllEndTime}, {Acc1, Acc2}) ->
        case State == ?sprite_hatch_state_do of
            true when AllEndTime > 0 andalso Now >= AllEndTime ->
                NS = S#sprite_hatch{state = ?sprite_hatch_state_finish},
                {Acc1, [NS | Acc2]};
            true when AllEndTime > 0 ->
                Timer1 = #timer{id = {sprite_hatch_timer, Id}, timeout = max(1, (AllEndTime - Now)) * 1000, times = 1, m = ?MODULE, f = apply_timer, a = [Id]},
                NAcc1 = role_timer:set(Timer1, Acc1),
                {NAcc1, [S | Acc2]};
            true ->
                NS = S#sprite_hatch{state = ?sprite_hatch_state_finish, do_point = NeedPiont, all_end_time = Now},
                Timer1 = #timer{id = {sprite_hatch_timer, Id}, timeout = 1 * 1000, times = 1, m = ?MODULE, f = apply_timer, a = [Id]},
                NAcc1 = role_timer:set(Timer1, Acc1),
                {NAcc1, [NS | Acc2]};
            _ ->
                {Acc1, [S | Acc2]}
        end
    end,
    {TimerRole, NList} = lists:foldl(Fun, {Role1, []}, List),
    MailRole = #role{m_sprite_hatch = MS} = do_privilege_mail(TimerRole),
    NewRole = MailRole#role{m_sprite_hatch = MS#m_sprite_hatch{list = NList}},
    {ok, NewRole}.

add_new(Role = #role{m_sprite_hatch = M = #m_sprite_hatch{list = List}}) ->
    AllIds = sprite_data:get_hatch_ids(),
    Fun = fun(Id, Acc) ->
        case lists:keyfind(Id, #sprite_hatch.id, Acc) of
            #sprite_hatch{} ->
                Acc;
            false ->
                [init_sprite_hatch(Id) | Acc]
        end
    end,
    NewList = lists:foldl(Fun, List, AllIds),
    NewM = M#m_sprite_hatch{list = NewList},
    Role#role{m_sprite_hatch = NewM}.
do_mail(Role = #role{p_bag = #package{items = Items}, m_sprite_hatch = #m_sprite_hatch{list = List}}) ->
    case var:get_var(Role, other, ?var_other_sprite_hatch_award, ?false) of
        ?false ->
            Role1 = var:set_var(Role, other, ?var_other_sprite_hatch_award, ?true),
            Fun = fun(#sprite_hatch{lev = Lev}, Acc) ->
                max(Lev, Acc)
            end,
            MaxLev = lists:foldl(Fun, 0, List),
            Now = date:unixtime(),
            NewRole =
            case sprite_data:get_lev_mail_award(MaxLev) of
                AwardList = [_|_] ->
                    Title = ?T("灵窝升级返还"),
                    Content = ?T("亲爱的冒险者大人：\n        全新精灵系统已经上线啦！欢迎您前往体验！\n        由于改版后灵窝等级的取消，现根据各位的灵窝等级，全数返还升级灵窝时消耗的钻石，请查收"),
                    {MailAssets, MailItems} = format:split_assets_items(AwardList),
                    Mail = {Title, Content, MailAssets, MailItems,  ?LS("灵窝升级返还"), ?day_s(3) + Now},
                    {ok, NNRole} = mail:add(Role1, Mail),
                    NNRole;
                _ ->
                    Role1
            end,
            AllLossId = [{BaseId, NumT} || #item{base_id = BaseId, quantity = NumT} <- Items, lists:member(BaseId, sprite_data:get_egg_bids())],
            EggAwards1 = item_lib:merge(lists:flatten([[{IdT2, NumT2 * NumT} || {IdT2, NumT2} <- sprite_data:get_reset_award(IdT)] || {IdT, NumT} <- AllLossId]), []),
            Fun2 = fun(#sprite_hatch{do_id = ItemId, state = State}, Acc2) ->
                case State == ?sprite_hatch_state_do orelse State == ?sprite_hatch_state_finish of
                    true ->
                        item_lib:merge(sprite_data:get_reset_award(ItemId), Acc2);
                    _ ->
                        Acc2
                end
                   end,
            ?INFO("精灵蛋补偿:~w", [{AllLossId, EggAwards1}]),
            case lists:foldl(Fun2, EggAwards1, List) of
                AllEggAward = [_|_] ->
                    Title2 = ?T("精灵孵化补偿"),
                    Content2 = ?T("亲爱的冒险者大人：\n        为了给大家带来更好的游玩体验，我们对【精灵系统】进行了优化！\n        这是您调整后的补发奖励，请查收～\n        感谢一路上的支持与陪伴~祝大大游戏愉快"),
                    {MailAssets2, MailItems2} = format:split_assets_items(AllEggAward),
                    Mail2 = {Title2, Content2, MailAssets2, MailItems2,  ?LS("精灵孵化补偿"), ?day_s(3) + Now},
                    {ok, NewRole3} = mail:add(NewRole, Mail2),
                    ?INFO("[~ts][~w] 精灵蛋补偿发放：~w", [Role#role.name, Role#role.id, AllEggAward]),
                    NewRole3;
                AllEggAward ->
                    ?ERR("[~ts][~w] 精灵蛋补偿失败：~w", [Role#role.name, Role#role.id, AllEggAward]),
                    NewRole
            end;
        _ ->
            Role
    end.

%% 发送特权邮件
do_privilege_mail(Role = #role{m_sprite_hatch = MS = #m_sprite_hatch{day_privilege_mail = ?false}}) ->
    case privilege:is_effect(Role, ?privilege_sprite_hatch) of
        true ->
            MailItem = sprite_data:get_const(daily_free_gift),
            {Assets, Items} = format:split_assets_items(MailItem),
            {ok, Role2} = mail:add(Role, {?T("孵化特权每日赠送"), ?T("尊敬的冒险者，今日份的精灵蛋已送到！！请注意查收~ "), Assets, Items, ?LS("孵化特权每日赠送"), ?day_s + date:unixtime()}),
            NewMS = MS#m_sprite_hatch{day_privilege_mail = ?true},
            Role2#role{m_sprite_hatch = NewMS};
        _ ->
            Role
    end;
do_privilege_mail(TimerRole) -> TimerRole.

%% 设置定时器
set_timer(Role, #sprite_hatch{id = Id, state = ?sprite_hatch_state_do}, TimeOut) ->
    Timer1 = #timer{id = {sprite_hatch_timer, Id}, timeout = TimeOut * 1000, times = 1, m = ?MODULE, f = apply_timer, a = [Id]},
    NRole = role_timer:set(Timer1, Role),
    NRole;
set_timer(Role, #sprite_hatch{id = Id}, _TimeOut) ->
    role_timer:del({sprite_hatch_timer, Id}, Role);
set_timer(Role, _S, _TimeOut) ->
    Role.
del_timer(Role, Id) ->
    role_timer:del({sprite_hatch_timer, Id}, Role).

%% @doc 登录
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_sprite_hatch = MS}) ->
    NewMS = MS#m_sprite_hatch{day_buy_list = [], day_privilege_mail = ?false},
    NewRole = Role#role{m_sprite_hatch = NewMS},
    NewRole2 = do_privilege_mail(NewRole),
    info(NewRole2),
    {ok, NewRole2}.

%% @doc 定时处理
-spec apply_timer(#role{}, Id :: integer()) -> {ok, #role{}}.
apply_timer(Role = #role{m_sprite_hatch = MS = #m_sprite_hatch{list = List}}, Id) ->
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        S = #sprite_hatch{id = Id, lev = Lev, state = ?sprite_hatch_state_do, need_point = NeedPiont, do_point = DoPoint} ->
%%            Now = date:unixtime(),
%%            NewDoPoint = DoPoint + 1,
%%            TimeOut = sprite_data:get_need_time(Lev),
            NewS = S#sprite_hatch{state = ?sprite_hatch_state_finish, do_point = NeedPiont},
%%            case NeedPiont =< NewDoPoint of
%%                true -> S#sprite_hatch{state = ?sprite_hatch_state_finish, do_point = NeedPiont};
%%                _ -> S#sprite_hatch{do_point = NewDoPoint, end_time = Now + TimeOut}
%%            end,
            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
            NewRole = Role#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList}},
%%            NewRole2 = set_timer(NewRole, NewS, TimeOut),
            update_hatch([NewS]),
            {ok, NewRole};
        _ ->
            {ok, Role}
    end.

%% @doc 激活触发
-spec fire(#role{}) -> {ok, #role{}} | {false, binary()}.
fire(Role) ->
    {NewRole, UpdateList} = chekc_open(Role),
    update_hatch(UpdateList),
    NewRole2 = do_privilege_mail(NewRole),
    NewRole2.

%% @doc 激活触发
-spec fire_HandBook(#role{}, term()) -> {ok, #role{}} | {false, binary()}.
fire_HandBook(Role = #role{m_sprite_hatch = MS = #m_sprite_hatch{handbook = HandBook}}, #evt_get_item{base_id = BaseId}) ->
    case item_data:get(BaseId) of
        #item_base{type = ?item_type_sprite} ->
            case lists:member(BaseId, HandBook) of
                true -> Role;
                _ ->
                    NewMS = MS#m_sprite_hatch{handbook = [BaseId | HandBook]},
                    sys_conn:pack_send(26520, {[BaseId]}),
                    NewRole = Role#role{m_sprite_hatch = NewMS},
                    NewRole2 = sprite_hatch:fire(NewRole),
                    NewRole2
            end;
        _ ->
            Role
    end;
fire_HandBook(Role, _) ->
    Role.

% 检查孵化器是否开启
chekc_open(Role = #role{lev = Lev, m_sprite_hatch = MS = #m_sprite_hatch{list = List}}) ->
    case Lev >= ?sprite_open_lev of
        true ->
            Fun = fun(S = #sprite_hatch{id = Id, is_open = IsOpen}, {Acc1, Acc2}) ->
                NewIsOpen = check_open(Role, Id, IsOpen),
                NewS = S#sprite_hatch{is_open = NewIsOpen},
                NAcc1 = [NewS | Acc1],
                NAcc2 = util:if_true(IsOpen == NewIsOpen, Acc2, [NewS | Acc2]),
                {NAcc1, NAcc2}
                  end,
            {NewList, UpdateList} = lists:foldl(Fun, {[], []}, List),
            NewMS = MS#m_sprite_hatch{list = NewList},
            NewRole = Role#role{m_sprite_hatch = NewMS},
            {NewRole, UpdateList};
        _ ->
            {Role, []}
    end.
check_open(Role = #role{lev = Lev}, Id) ->
    check_open(Role = #role{lev = Lev}, Id, ?false);
check_open(#role_robot{lev = Lev}, Id) ->
    case sprite_data:get_hatch_cond(Id) of
        {lev, NeedLev} when Lev >= NeedLev -> true;
        _ ->
            false
    end.
check_open(Role = #role{lev = Lev, m_sprite_hatch = #m_sprite_hatch{handbook = HandBook}, m_sprite_tree = #m_sprite_tree{lev = TreeLev, break_lev = BreakLev, max_power = MaxTreePower}}, Id, OldStateT) ->
    OldState = util:int_bool(OldStateT),
    Expend = sprite_data:get_hatch_open_expend(Id),
    case sprite_data:get_hatch_cond(Id) of
        {lev, NeedLev} when Lev >= NeedLev -> ?true;
        {privilege, PrivilegeId} ->
            util:int_bool(privilege:is_effect(Role, PrivilegeId));
        {sprite_tree_break, NeedBreakLev} when BreakLev >= NeedBreakLev andalso OldState == 0 ->
            case Expend =/= [] of
                true -> 2;
                _ -> 1
            end;
        {sprite_tree_lv, NeedTreeLev} when TreeLev >= NeedTreeLev andalso OldState == 0 ->
            case Expend =/= [] of
                true -> 2;
                _ -> 1
            end;
        {has_any_sprite, Sprites} when OldState == 0 ->
            case [Bid || Bid <- HandBook, lists:member(Bid, Sprites)] of
                [_ | _] when Expend =/= [] -> 2;
                [_ | _] -> 1;
                _ -> OldState
            end;
        {sprite_tree_power, NeedPower} when OldState == 0 ->
            case MaxTreePower >= NeedPower of
                true when Expend =/= [] -> 2;
                true -> 1;
                _ -> OldState
            end;
        {sprite_power, NeedPower} when OldState == 0 ->
            SpritePower = sprite_tree:calc_sprite_power(Role),
            case SpritePower >= NeedPower of
                true when Expend =/= [] -> 2;
                true -> 1;
                _ -> OldState
            end;
        _ ->
            OldState
    end.

%% @doc 精灵孵化器激活
-spec sprite_hatch_open(#role{}, Id :: integer()) -> {ok, #role{}} | {false, binary()}.
sprite_hatch_open(Role = #role{m_vip = #m_vip{lev = VipLev}, m_sprite_hatch = MS = #m_sprite_hatch{list = List}}, Id) ->
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        S = #sprite_hatch{is_open = 2} ->
            case sprite_data:get_hatch_open_expend(Id) of
                Expend = [_|_] ->
                    Loss = format:val_to_loss(Expend, sprite_hatch_open),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            log:log_gain(Loss, Role, NRole, ?log_sprite_hatch_lev, util:fbin(?LS("精灵孵化器激活:~w"), [Id])),
                            NewS = S#sprite_hatch{is_open = ?true},
                            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
                            NewRole = NRole#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList}},
                            update_hatch(NewList),
                            {ok, NewRole};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 孵化器升级
-spec lev_up(#role{}, Id :: integer()) -> {ok, #role{}} | {false, binary()}.
lev_up(Role = #role{m_vip = #m_vip{lev = VipLev}, m_sprite_hatch = MS = #m_sprite_hatch{list = List}}, Id) ->
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        #sprite_hatch{lev = Lev} ->
            MaxLev = sprite_data:get_lev_max(),
            case sprite_data:get_lev_expend(Lev + 1) of
                _ when Lev >= MaxLev ->
                    {false, ?T("等级已满")};
                {LimitVip, Expend} when VipLev >= LimitVip andalso is_list(Expend) ->
                    Loss = format:val_to_loss(Expend, sprite_hatch_lev_up),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            NewLev = Lev + 1,
                            log:log_gain(Loss, Role, NRole, ?log_sprite_hatch_lev, util:fbin(?LS("孵化器升级:~w,~w"), [Id, Lev])),
%%                            NewS = S#sprite_hatch{lev = NewLev},
%%                            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
                            NewList = [ST#sprite_hatch{lev = NewLev} || ST <- List],
                            NewRole = NRole#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList}},
                            update_hatch(NewList),
                            {ok, NewRole, NewLev};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                {LimitVip, Expend} when is_list(Expend) ->
                    {false, util:fbin(?T("VIP~w才能继续升级"), [LimitVip])};
                _ ->
                    {false, ?T("等级已满")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 开始孵化
-spec sprite_hatch_start(#role{}, Id :: integer(), ItemBid :: integer()) -> {ok, #role{}} | {false, binary()}.
sprite_hatch_start(Role = #role{m_sprite_hatch = MS = #m_sprite_hatch{list = List}}, Id, ItemBid) ->
    HasPrivilege = privilege:is_effect(Role, ?privilege_sprite_hatch),
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        _ when (Id ==2 orelse Id == 3)andalso HasPrivilege == false ->
            {false, ?T("特权未激活")};
        S = #sprite_hatch{lev = Lev, state = ?sprite_hatch_state_none, is_open = ?true} ->
            case sprite_data:get_need_piont(ItemBid) of
                NeedPiont when is_integer(NeedPiont) andalso NeedPiont > 0 ->
                    Loss = format:val_to_loss([{ItemBid, 1}], sprite_hatch_start),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole} ->
                            log:log_gain(Loss, Role, NRole, ?log_sprite_hatch_start, util:fbin(?LS("孵化器开始:孵化器id~w,蛋id~w,所需点数:~w"), [Id, ItemBid, NeedPiont])),
                            #item_base{quality = Quality} = item_data:get(ItemBid),
%%                            log:save(join, {NRole, ?LS("灵窝使用"), util:fbin(?LS("灵窝~w~ts"), [Id, get_quality_name(Quality)])}),
                            Now = date:unixtime(),
                            TimeOut = sprite_data:get_need_time(Lev),
                            NeedTime = sprite_data:get_const(hatch_rate) * NeedPiont,
                            NewS = S#sprite_hatch{do_id = ItemBid, all_end_time = Now + NeedTime, end_time = Now + TimeOut, need_point = NeedPiont, do_point = 0, state = ?sprite_hatch_state_do},
                            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
                            NewRole = NRole#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList}},
                            NewRole2 = set_timer(NewRole, NewS, NeedTime),
                            update_hatch([NewS]),
                            {ok, NewRole2};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                NeedPiont when is_integer(NeedPiont) ->
                    ?ERR("孵化配置出错，所需点数为0，bid:~w", [ItemBid]),
                    {false, ?T("配置出错")};
                _ ->
                    {false, ?T("参数错误")}
            end;
        #sprite_hatch{is_open = ?false} ->
            {false, ?T("该孵化器未激活")};
        _ ->
            {false, ?T("该孵化器正在孵化")}
    end.
get_quality_name(4) -> ?LS("橙蛋");
get_quality_name(3) -> ?LS("紫蛋");
get_quality_name(_) -> ?LS("蓝蛋").

%% @doc 加速孵化
-spec sprite_hatch_expedite(#role{}, Id :: integer(), ItemBid :: integer(), Num :: integer(), Type::integer()) -> {ok, #role{}} | {false, binary()}.
sprite_hatch_expedite(Role = #role{m_sprite_hatch = #m_sprite_hatch{list = List, day_buy_list = DayBuyList}}, Id, ItemBid, Num, Type) ->
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        S = #sprite_hatch{state = ?sprite_hatch_state_do, lev = Lev, need_point = NeedPiont, do_point = DoPoint} ->
            case sprite_data:get_del_piont(ItemBid) of
                DelPiont when is_integer(DelPiont) andalso DelPiont > 0 ->
                    Loss = format:val_to_loss([{ItemBid, Num}], sprite_hatch_expedite),
                    case role_gain:do(Role, Loss) of
                        {ok, NRole = #role{m_sprite_hatch = MS}} ->
                            log:log_gain(Loss, Role, NRole, ?log_sprite_hatch_expedite, util:fbin(?LS("加速孵化:孵化器id~w,蛋id~w,所需点数:~w"), [Id, {ItemBid, Num}, NeedPiont])),
                            NewDoPoint = DoPoint + DelPiont * Num,
                            NewS =
                                case NeedPiont =< NewDoPoint of
                                    true -> S#sprite_hatch{state = ?sprite_hatch_state_finish, do_point = NeedPiont};
                                    _ -> S#sprite_hatch{do_point = NewDoPoint}
                                end,
                            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
                            NewRole = NRole#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList}},
                            TimeOut = sprite_data:get_need_time(Lev),
                            NewRole2 = set_timer(NewRole, NewS, TimeOut),
                            update_hatch([NewS]),
                            NewRole3 = role_trigger:fire([#evt_sprite_hatch_expedite{}], NewRole2),
                            {ok, NewRole3};
                        _ when Type == ?true ->
                            {CanBuy, Expend, LimitCount} = sprite_data:get_item_buy_info(ItemBid),
                            DayCount = list_util:keyfind(ItemBid, DayBuyList, 0),
                            NewDayCount = DayCount + Num,
                            case NewDayCount > LimitCount of
                                true ->
                                    {false, ?T("今日购买已达上限")};
                                _ when CanBuy == ?true ->
                                    Loss2 = format:val_to_loss([{ExpendId, ExpendNum * Num} || {ExpendId, ExpendNum} <- Expend], sprite_hatch_buy_item),
                                    case role_gain:do_notice(Role, Loss2) of
                                        {ok, NRole = #role{m_sprite_hatch = MS}} ->
                                            log:log_gain(Loss2, Role, NRole, ?log_sprite_hatch_expedite,
                                                util:fbin(?LS("钻石加速孵化:孵化器id~w,蛋id~w,所需点数:~w"), [Id, {ItemBid, Num}, NeedPiont])),
                                            NewDoPoint = DoPoint + DelPiont,
                                            NewS =
                                                case NeedPiont =< NewDoPoint of
                                                    true -> S#sprite_hatch{state = ?sprite_hatch_state_finish, do_point = NeedPiont};
                                                    _ -> S#sprite_hatch{do_point = NewDoPoint}
                                                end,
                                            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
                                            NewMS = MS#m_sprite_hatch{day_buy_list = lists:keystore(ItemBid, 1, DayBuyList, {ItemBid, NewDayCount}), list = NewList},
                                            NewRole = NRole#role{m_sprite_hatch = NewMS},
                                            TimeOut = sprite_data:get_need_time(Lev),
                                            NewRole2 = set_timer(NewRole, NewS, TimeOut),
                                            update_hatch([NewS]),
                                            NewRole3 = role_trigger:fire([#evt_sprite_hatch_expedite{}], NewRole2),
                                            info(NewRole3),
                                            {ok, NewRole3};
                                        {false, #loss{msg = Msg}} ->
                                            {false, Msg};
                                        {false, #gain{msg = Msg}} ->
                                            {false, Msg}
                                    end;
                                _ ->
                                    {false, ?T("该物品不能购买")}
                            end;
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                DelPiont when is_integer(DelPiont) ->
                    ?ERR("孵化配置出错，所需点数为0，bid:~w", [ItemBid]),
                    {false, ?T("配置出错")};
                _ ->
                    {false, ?T("参数错误")}
            end;
        _ ->
            {false, ?T("该孵化器未开始孵化")}
    end.

%% @doc 终止孵化
-spec sprite_hatch_stop(#role{}, Id :: integer()) -> {ok, #role{}} | {false, binary()}.
sprite_hatch_stop(Role = #role{m_sprite_hatch = #m_sprite_hatch{list = List}}, Id) ->
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        S = #sprite_hatch{state = ?sprite_hatch_state_do, do_id = DoId} ->
            Gain = format:val_to_gain([{DoId, 1}], sprite_hatch_stop),
            case role_gain:do(Role, Gain) of
                {ok, NRole = #role{m_sprite_hatch = MS}} ->
                    log:log_gain(Gain, Role, NRole, ?log_sprite_hatch_stop, util:fbin(?LS("终止孵化:孵化器id~w,蛋id~w"), [Id, DoId])),
                    NewS = S#sprite_hatch{do_id = 0, need_point = 0, do_point = 0, state = ?sprite_hatch_state_none},
                    NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
                    NewRole = NRole#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList}},
                    NewRole2 = del_timer(NewRole, Id),
                    update_hatch([NewS]),
                    {ok, NewRole2};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("该孵化器未开始孵化")}
    end.

%% @doc 孵化结束
-spec sprite_hatch_finish(#role{}, Id :: integer()) -> {ok, #role{}} | {false, binary()}.
sprite_hatch_finish(Role = #role{m_sprite_hatch = #m_sprite_hatch{list = List, baodi_info = BaodiInfo}}, Id) ->
    case lists:keyfind(Id, #sprite_hatch.id, List) of
        S = #sprite_hatch{state = ?sprite_hatch_state_finish, do_id = DoId} ->
            BaodiCount = sprite_data:get_baodi_count(DoId),
            DoBaodiCount = list_util:keyfind(DoId, BaodiInfo, 0),
            case sprite_data:get_hatch_award(DoId) of
                {DropId1, BaodiDropIds, DropId2, Award} ->
                    IsBaodi = DoBaodiCount >= BaodiCount andalso BaodiCount > 0,
                    DropIds = case IsBaodi of
                          true -> BaodiDropIds ++ DropId2;
                          _ -> DropId1 ++ DropId2
                      end,
                    {Items1, NoticeMsg} =
                        case drop_lib:common_drop(Role, DropIds) of
                            [{_, DropItems, _, NoticeMsgT}] -> {[{Bid,Val} || {Bid,_,Val} <- DropItems], NoticeMsgT};
                            _ -> {[], <<>>}
                        end,
                    Items = item_lib:merge(Award, Items1),
                    Gain = format:val_to_gain(Items, sprite_hatch_finish),
                    case role_gain:do(Role, Gain) of
                        {ok, NRole = #role{m_sprite_hatch = MS}} ->
                            log:log_gain(Gain, Role, NRole, ?log_sprite_hatch_finish, util:fbin(?LS("孵化领取奖励:孵化器id~w,蛋id~w"), [Id, DoId])),
                            NewBaodiInfo = calc_baodi(BaodiInfo, DoId, Items1, IsBaodi, BaodiCount, DoBaodiCount),
                            NewS = S#sprite_hatch{do_id = 0, need_point = 0, do_point = 0, state = ?sprite_hatch_state_none},
                            NewList = lists:keyreplace(Id, #sprite_hatch.id, List, NewS),
                            NewRole = NRole#role{m_sprite_hatch = MS#m_sprite_hatch{list = NewList, baodi_info = NewBaodiInfo}},
                            NewRole2 = del_timer(NewRole, Id),
                            update_hatch([NewS]),
                            NewRole3 = role_trigger:fire([#evt_sprite_hatch{}, #evt_appoint_sprite{bids = Items}], NewRole2),
                            drop_lib:drop_notice(NoticeMsg),
                            {ok, NewRole3, Items};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("该孵化器未完成孵化1")}
            end;
        _ ->
            {false, ?T("该孵化器未完成孵化")}
    end.

% 保底信息计算
calc_baodi(BaodiInfo, DoId, _Items1, true, _BaodiCount, _DoBaodiCount) ->
    lists:keystore(DoId, 1, BaodiInfo, {DoId, 0});
calc_baodi(BaodiInfo, DoId, Items, _IsBaodi, BaodiCount, DoBaodiCount) when BaodiCount > 0 ->
    BaodiQuality = sprite_data:get_baodi_quality(DoId),
    Fun = fun({BaseId, _}, Acc) ->
        case item_data:get(BaseId) of
            #item_base{type = ?item_type_sprite, quality = Q} when Q >= BaodiQuality -> [{Q, 1} | Acc];
            _ -> Acc
        end
    end,
    case lists:foldl(Fun, [], Items) of
        [_ | _] ->
            lists:keystore(DoId, 1, BaodiInfo, {DoId, 0});
        _ ->
            lists:keystore(DoId, 1, BaodiInfo, {DoId, DoBaodiCount + 1})
    end;
calc_baodi(BaodiInfo, _DoId, _Items, _IsBaodi, _BaodiCount, _DoBaodiCount) ->
    BaodiInfo.

%% @doc 购买精灵道具
-spec sprite_hatch_buy_item(#role{}, Type :: integer(), ItemBid :: integer(), Num :: integer()) -> {ok, #role{}} | {false, binary()}.
sprite_hatch_buy_item(Role = #role{m_sprite_hatch = #m_sprite_hatch{day_buy_list = DayBuyList}}, Type, ItemBid, Num) ->
    {CanBuy, Expend, LimitCount} = case Type == 1 of
         true -> sprite_data:get_egg_buy_info(ItemBid);
         _ -> sprite_data:get_item_buy_info(ItemBid)
     end,
    DayCount = list_util:keyfind(ItemBid, DayBuyList, 0),
    NewDayCount = DayCount + Num,
    case NewDayCount > LimitCount of
        true ->
            {false, ?T("今日购买已达上限")};
        _ when CanBuy == ?true ->
            Gain = format:val_to_gain([{ItemBid, Num}], sprite_hatch_buy_item),
            Loss = format:val_to_loss([{ExpendId, ExpendNum * Num} || {ExpendId, ExpendNum} <- Expend], sprite_hatch_buy_item),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole = #role{m_sprite_hatch = MS}} ->
                    LS = util:if_true(Type == 1, ?log_sprite_hatch_buy_egg, ?log_sprite_hatch_buy_item),
                    log:log_gain(Gain ++ Loss, Role, NRole, LS, util:fbin(?LS("购买精灵道具:类型~w,数量~w,今日已购买:~w"), [Type, Num, DayCount])),
                    NewS = MS#m_sprite_hatch{day_buy_list = lists:keystore(ItemBid, 1, DayBuyList, {ItemBid, NewDayCount})},
                    NewRole = NRole#role{m_sprite_hatch = NewS},
                    {ok, NewRole, NewDayCount};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("该物品不能购买")}
    end.

%% @doc 精灵合成
-spec sprite_compound(#role{}, ItemBid :: integer(), Num :: integer(), 0|1) -> {ok, #role{}} | {false, binary()}.
sprite_compound(Role, ItemBid, Num, 0) ->  %% 背包合成
    case sprite_data:get_sprite_compound_info(ItemBid) of
        {Expend, AwardId} ->
            Gain = format:val_to_gain([{AwardId, Num}], sprite_compound),
            Loss = format:val_to_loss(item_lib:merge([{ItemBid, Num}], [{ItemId, ItemNum * Num} || {ItemId, ItemNum} <- Expend]), sprite_compound),
            case role_gain:do_notice(Role, Gain ++ Loss) of
                {ok, NRole} ->
                    log:log_gain(Gain ++ Loss, Role, NRole, ?log_sprite_compound, util:fbin(?LS("精灵合成:~w"), [ItemBid])),
                    NRole1 = role_trigger:fire([#evt_sprite_compound{}, #evt_appoint_sprite_compound{bids = [AwardId]}], NRole),
                    NewRole = sprite_formation:compound_exchange_sprites(NRole1, ItemBid, AwardId),
                    {ok, NewRole};
                {false, #loss{msg = Msg}} ->
                    {false, Msg};
                {false, #gain{msg = Msg}} ->
                    {false, Msg}
            end;
        _ ->
            {false, ?T("参数错误")}
    end;
sprite_compound(Role = #role{m_sprite_tree = MS = #m_sprite_tree{sprites = Sprites}}, ItemBid, Num, Pos) ->  %% 精灵上阵合成
    case lists:keyfind(Pos, 1, Sprites) of
        {_, ItemBid} ->
            case sprite_data:get_sprite_compound_info(ItemBid) of
                {Expend, AwardId} ->
                    Loss = format:val_to_loss([{ItemId, ItemNum * Num} || {ItemId, ItemNum} <- Expend], sprite_compound),
                    case role_gain:do_notice(Role, Loss) of
                        {ok, NRole} ->
                            log:log_gain(Loss, Role, NRole, ?log_sprite_compound, util:fbin(?LS("精灵合成:~w"), [ItemBid])),
                            NewMS = MS#m_sprite_tree{sprites = lists:keyreplace(Pos, 1, Sprites, {Pos, AwardId})},
                            NewRole1 = NRole#role{m_sprite_tree = NewMS},
                            NewRole = sprite_tree:calc_attr(NewRole1),
                            sprite_tree:info(NewRole),
                            arena_elite_mirror:update_mirror(NewRole),
                            NewRole2 = role_trigger:fire([#evt_sprite_compound{}, #evt_appoint_sprite_compound{bids = [AwardId]}], NewRole),
                            NewRole3 = fire_HandBook(NewRole2, #evt_get_item{base_id = AwardId}),
                            NewRole4 = sprite_formation:compound_exchange_sprites(NewRole3, ItemBid, AwardId),
                            {ok, NewRole4};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("参数错误1")}
            end;
        _ ->
            {false, ?T("参数错误")}
    end.

%% @doc 孵化器信息
-spec info(#role{}) -> ok.
info(#role{m_sprite_hatch = #m_sprite_hatch{list = List, day_buy_list = BuyList}}) ->
    sys_conn:pack_send(26500, {List, BuyList}).

%% @doc 精灵图鉴信息
-spec handbook_info(#role{}) -> ok.
handbook_info(#role{m_sprite_hatch = #m_sprite_hatch{handbook = HandBook}}) ->
    sys_conn:pack_send(26509, {HandBook}).

%% @doc 推送孵化器变化
-spec update_hatch(list()) -> ok.
update_hatch([]) -> ok;
update_hatch(UpdateList) ->
    sys_conn:pack_send(26501, {UpdateList}).

%% @doc 精灵重生活动
-spec sprite_holiday_decompound(#role{}, ItemBid :: integer()) -> {ok, #role{}} | {false, binary()}.
sprite_holiday_decompound(Role, ItemBid) ->  %% 背包合成
    case holiday_lib:get_open_holiday(Role, [?hd_3044_func_sprite_decompound, ?hd_93044_func_sprite_decompound, ?hd_993044_func_sprite_decompound]) of
        #holiday{camp_id = CampId} ->
            case sprite_data:get_sprite_holiday_decompound({CampId, ItemBid}) of
                Award = [_ | _] ->
                    Gain = format:val_to_gain(Award, sprite_holiday_decompound),
                    Loss = format:val_to_loss([{ItemBid, 1}], sprite_holiday_decompound),
                    GL = Gain ++ Loss,
                    case role_gain:do_notice(Role, GL) of
                        {ok, NewRole} ->
                            log:log_gain(GL, Role, NewRole, ?log_sprite_holiday_decompound, util:fbin(?LS("精灵回退:~w"), [ItemBid])),
                            NewRole1 = sprite_formation:clear_up_sprites(NewRole),
                            {ok, NewRole1};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("该精灵不能回退")}
            end;
        _ ->
            {false, ?T("活动未开启")}
    end.
