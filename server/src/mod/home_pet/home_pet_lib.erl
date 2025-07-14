%%----------------------------------------------------
%% 宠物出行相关
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(home_pet_lib).
-export([
    init/0
    ,login/1
    ,zero_flush/1
    ,info/1
    ,set_items/2
    ,set_name/2
    ,evt_reward/2
    ,dialogue/2
    ,dialogue_pay/1
    ,fire_open/2
    ,add_photos/2
    ,add_diarys/2
    ,push_vigor/1
    ,push_evt/1
    ,push_all_evt/1
    ,push_all_acc_items/1
    ,push_all_photos/2
    ,del_all_photos/3
]).
-export([
    gm_fire_open/1
    ,gm_do_out/1
    ,gm_set_vigor/2
    ,gm_go_home/1
]).
-include("common.hrl").
-include("role.hrl").
-include("home_pet.hrl").
-include("gain.hrl").
-include("log.hrl").
-include("login.hrl").
-include("item.hrl").
-include("package.hrl").
-include("trigger.hrl").

%% @doc gm:宠物解锁
gm_fire_open(Role) ->
    fire_open(Role, #evt_finish_guide{base_id = drama_data:get_const(home_pet_dump_id)}).
%% @doc gm:宠物出行
gm_do_out(Role = #role{m_home_pet = MPet = #m_home_pet{state = ?home_pet_state_home}}) ->
    Now = date:unixtime(),
    case home_pet_evt:do_out(Role#role{m_home_pet = MPet#m_home_pet{vigor = 100}}, Now) of
        no_item ->
            {false, ?T("行囊未配置")};
        {ok, NRole = #role{m_home_pet = #m_home_pet{state = ?home_pet_state_out}}} ->  %% 判断为宠物出行了
            NRole2 = role_timer:del(home_pet_add_vigor, NRole),
            {ok, NewRole} = home_pet_evt:set_evt_clock(NRole2, out),
            info(NewRole),
            {ok, NewRole};
        {_, _NRole} ->
            {false, ?T("配置出错")}
    end;
gm_do_out(_) ->
    {false, ?T("宠物正在出行")}.
%% @doc gm:宠物回家
gm_go_home(Role = #role{m_home_pet = #m_home_pet{state = ?home_pet_state_out}}) ->
    Role2 = home_pet_evt:do_calc_go_home(Role),
    set_timer(Role2);
gm_go_home(_) ->
    {false, ?T("宠物已在家")}.
%% @doc gm:宠物恢复精力
gm_set_vigor(Role = #role{m_home_pet = MPet = #m_home_pet{state = ?home_pet_state_home}}, Val) ->
    Role#role{m_home_pet = MPet#m_home_pet{vigor = Val}};
gm_set_vigor(Role, _) ->
    notice:alert(?T("宠物出行, 不能回复精力")),
    Role.


%% @doc 初始化
-spec init() -> #m_home_pet{}.
init() -> #m_home_pet{
    name = ?T("二哈")
    ,vigor = home_pet_data:get_const(power_initial_value)
}.

%% @doc 解锁
-spec fire_open(#role{}, term()) -> #role{}.
fire_open(Role = #role{m_home_pet = MPet = #m_home_pet{state = ?home_pet_state_none}}, #evt_finish_guide{base_id = BaseId}) ->
    case BaseId == drama_data:get_const(home_pet_dump_id) of
        false ->
            {ok, Role};
        _ ->
            Now = date:unixtime(),
            EvtList1 = home_pet_data:get_const(initial_sid),
            EvtList = [{EvtId, Now, EvtSid, EvtAward} || {EvtId, EvtSid, EvtAward} <- EvtList1],
            NRole = Role#role{m_home_pet = MPet#m_home_pet{
                state = ?home_pet_state_home
                ,set_item = []
                ,calc_time = Now + home_pet_data:get_const(travel_judgement_interval)
                ,vigor_time = Now + home_pet_data:get_const(power_recovery_speed)
                ,fire_time = Now
                ,next_evt_id = length(EvtList) + 1
                ,acc_evts = EvtList
            }},
            home_pet_lib:info(NRole),
            push_evt(NRole),
            set_timer(NRole)
    end;
fire_open(Role, _) ->
    {ok, Role}.

%% @doc 登录处理
-spec login(#role{}) -> {ok, #role{}}.
login(Role = #role{m_home_pet = MPet = #m_home_pet{name = Name}}) ->
    NewName = util:if_true(is_binary(Name), Name, ?T("二哈")),
    Role1 = Role#role{m_home_pet = MPet#m_home_pet{name = NewName}},
    NRole = home_pet:do_login(Role1, date:unixtime()),
    set_timer(NRole).

%% @doc 0点更新
-spec zero_flush(#role{}) -> {ok, #role{}}.
zero_flush(Role = #role{m_home_pet = MPet}) ->
    NMPet = MPet#m_home_pet{day_feed = 0, day_talk = 0},
    NRole = Role#role{m_home_pet = NMPet},
    info(NRole),
    {ok, NRole}.

%% @doc 设置定时器
set_timer(Role) ->
    {ok, Role2} = home_pet_evt:set_add_vigor(Role),
    home_pet_evt:do_set_next_evt(Role2).

%% @doc 请求萌宠信息
-spec info(#role{}) -> ok.
info(#role{m_home_pet = #m_home_pet{id = Id, state = State, vigor = Vigor, name = Name,
    vigor_time = VigorTime, set_item = SetItem, rename_count = Count, day_talk = DayTalk, day_feed = DayFeed}}) ->
    sys_conn:pack_send(26100, {Id, Name, State, Vigor, VigorTime, SetItem, Count, DayTalk, DayFeed}).

%% @doc 设置宠物行囊
-spec set_items(#role{}, pos_integer()) -> ok.
set_items(Role = #role{m_home_pet = MHPet = #m_home_pet{state = ?home_pet_state_out}}, Items) ->
    case [{Key, Id} || {Key, Id} <- Items, not lists:member(Key, [?home_pet_bag_next_hood, ?home_pet_bag_next_item])] of
        [_ | _] ->
            {false, ?T("宠物出行中, 不能设置行囊")};
        _ ->
            case check_items(Role, [], Items) of
                true ->
                    Role1 = Role#role{m_home_pet = MHPet#m_home_pet{set_item = Items}},
                    {ok, Role1};
                {false, Msg} ->
                    {false, Msg}
            end
    end;
set_items(Role = #role{m_home_pet = MHPet}, Items) ->
    case check_items(Role, [], Items) of
        true ->
            Role1 = Role#role{m_home_pet = MHPet#m_home_pet{set_item = Items}},
            Role2 = case lists:keymember(?home_pet_bag_hood, 1, Items) of
                        true ->
                            role_trigger:fire(#evt_home_pet_set_items{}, Role1);
                        _ ->
                             Role1
                    end,
            home_pet_evt:check_home_pet_out(Role2);
        {false, Msg} ->
            {false, Msg}
    end.
check_items(_Role, _Ids, []) -> true;
check_items(Role, Ids, [{Key, Id} | Items]) ->
    case lists:keyfind(Id, 1, Ids) of
        {_, UseCount} when UseCount == 1 ->
            {false, ?T("参数错误1")};
        _ ->
            case check_key_id(Role, Key, Id) of
                {true, Count} ->
                    check_items(Role, [{Id, Count} | Ids], Items);
                {false, Msg} ->
                    {false, Msg}
            end
    end.
check_key_id(Role, Key, Id) ->
    case package:fetch(?package_type_pet, Id, Role) of
        {ok, #item{type = ?item_type_pet_hood, quantity = Quantity, extra = Extra}} when Key == ?home_pet_bag_hood orelse Key == ?home_pet_bag_next_hood ->
            UseCount = case lists:keyfind(?item_extra_pet_item_use_count, 1, Extra) of
                {_, 0} -> 999;
                _ -> Quantity
            end,
            {true, UseCount};
        {ok, #item{type = ?item_type_pet_item, quantity = Quantity, extra = Extra}} when Key == ?home_pet_bag_item orelse Key == ?home_pet_bag_next_item ->
%%            UseCount = list_util:keyfind(?item_extra_pet_item_use_count, Extra, Quantity),
            UseCount = case lists:keyfind(?item_extra_pet_item_use_count, 1, Extra) of
                {_, 0} -> 999;
                _ -> Quantity
            end,
            {true, UseCount};
        _ ->
            ?DEBUG("参数错误2:~w", [{Key, Id, package:fetch(?package_type_pet, Id, Role)}]),
            {false, ?T("参数错误2")}
    end.

%% @doc 宠物事件奖励领取
-spec evt_reward(#role{}, pos_integer()) -> ok.
evt_reward(Role = #role{m_home_pet = #m_home_pet{state = Satet, city = City, acc_evts = AccEvts}}, EvtId) ->
    case lists:keyfind(EvtId, 1, AccEvts) of
        {_, _, EvtSid, Awards} ->
            GL = format:val_to_gain(Awards, home_pet_evt_reward),
            case role_gain:do_mail(Role, GL, ?T("萌宠出行奖励补发"), ?T("尊敬的玩家，您在萌宠出行领取奖励时背包已满。请收下本次返还奖励"), ?mail_home_pet, #gain_loss_opts{need_notify_fail_item = true}) of
                {ok, NRole = #role{m_home_pet = MPet = #m_home_pet{acc_evts = AccEvts2, do_evts = DoEvts}}, _} ->
                    log:log_gain(GL, Role, NRole, ?log_home_pet_evt, util:fbin("萌宠出行事件领取: city:~w id:~w; sid:~w; bid:~w", [City, EvtId, EvtSid, Awards])),

                    NAccEvts = lists:keydelete(EvtId, 1, AccEvts2),
                    NDoEvts =
                    case NAccEvts of
                        [] when Satet == ?home_pet_state_home -> [];
                        _ -> [EvtId | DoEvts]
                    end,
                    NMPet = MPet#m_home_pet{acc_evts = NAccEvts, do_evts = NDoEvts},
                    NRole2 = NRole#role{m_home_pet = NMPet},
                    NRole3 = do_fire_items(NRole2, Awards),
                    {ok, NRole3, Awards};
                _ ->
                    {false, ?T("奖励获取失败")}
            end;
        _ ->
            {false, ?T("奖励已领取")}
    end.
do_fire_items(Role, []) -> Role;
do_fire_items(Role = #role{m_home_pet = MPet = #m_home_pet{acc_items = AccItems}}, [{Id, Num} | Awards]) ->
    case lists:member(Id, AccItems) of
        true ->
            do_fire_items(Role, Awards);
        _ ->
            case item_data:get(Id) of
                #item_base{type = ?item_type_pet_spe} ->
                    NMPet = MPet#m_home_pet{acc_items = [Id | lists:delete(Id, AccItems)]},
                    NRole = Role#role{m_home_pet = NMPet},
                    NewRole = role_trigger:fire([#evt_get_speciality{}], NRole),
                    do_fire_items(NewRole, Awards);
                #item_base{type = ?item_type_home_item, quality = ?quality_red} ->
                    NewRole = role_trigger:fire([#evt_get_furniture{num = Num}], Role),
                    do_fire_items(NewRole, Awards);
                _ ->
                    do_fire_items(Role, Awards)
            end
    end.

%% @doc 宠物对话
-spec dialogue(#role{}, pos_integer()) -> ok.
dialogue(Role = #role{m_home_pet = #m_home_pet{day_feed = OldDayFeed, day_talk = OldDayTalk, vigor = OldVigor}}, Type) ->
    Count = get_dialogue_count(Role, Type),
    LimitCount = get_limit_dialogue_count(Type),
    case Count >= LimitCount of
        true when Type == 2 -> {false, ?T("萌宠今天不需要零花钱了啦~")};
        true -> {false, ?T("萌宠今天累了啦~")};
        _ ->
            case util:rand_list(home_pet_data:get_dialogue_rand_list(Type), 2) of
                {RandId, _} ->
                    case home_pet_data:get_dialogue_info(RandId) of
                        {[], AddVigor, Award} ->
                            GL = format:val_to_gain(Award, home_pet_dialogue_pay),
                            case role_gain:do_notice(Role, GL, #gain_loss_opts{type = ?gain_notice_text}) of
                                {ok, NRoleT} ->
                                    log:log_gain(GL, Role, NRoleT, ?log_home_pet_dialogue, util:fbin("萌宠互动操作:id:~w; 精力值增加:~w", [RandId, AddVigor])),
                                    NRole = #role{m_home_pet = MPet = #m_home_pet{day_feed = DayFeed, day_talk = DayTalk, vigor = Vigor}} = del_count(NRoleT, Type),
                                    NVigor = min(home_pet_data:get_const(power_upper_limit), Vigor+ AddVigor),
                                    NewRole = NRole#role{m_home_pet = MPet#m_home_pet{vigor = NVigor}},
                                    do_dialogue_notice(Vigor, AddVigor),
                                    {ok, NewRole, RandId, ?false, DayTalk, DayFeed, NVigor};
                                {false, #gain{msg = Msg}} ->
                                    {false, Msg};
                                {false, #loss{msg = Msg}} ->
                                    {false, Msg}
                            end;
                        {_Expend, _AddVigor, _} ->
                            put(home_pet_dialogue, {RandId, Type}),
                            {ok, Role, RandId, ?true, OldDayTalk, OldDayFeed, OldVigor};
                        _ ->
                            {false, ?T("参数错误")}
                    end;
                _ ->
                    ?ERR("[~ts] ~w宠物对话类型出错:~w", [Role#role.name, Role#role.id, Type]),
                    {false, ?T("参数错误")}
            end
    end.

%% @doc 宠物对话支付道具
-spec dialogue_pay(#role{}) -> ok.
dialogue_pay(Role) ->
    case get(home_pet_dialogue) of
        {RandId, Type} when is_integer(RandId) ->
            case home_pet_data:get_dialogue_info(RandId) of
                {Expend = [_ | _], AddVigor, Award} ->
                    GLoss = format:val_to_loss(Expend, home_pet_dialogue_pay),
                    Gain = format:val_to_gain(Award, home_pet_dialogue_pay),
                    case role_gain:do_notice(Role, Gain ++ GLoss, #gain_loss_opts{type = ?gain_notice_text}) of
                        {ok, NRole} ->
                            log:log_gain(Gain ++ GLoss, Role, NRole, ?log_home_pet_dialogue, util:fbin("萌宠互动操作:id:~w; 精力值增加:~w", [RandId, AddVigor])),
                            NRole2 = #role{m_home_pet = MPet = #m_home_pet{day_feed = DayFeed, day_talk = DayTalk, vigor = Vigor}} = del_count(NRole, Type),
                            NVigor = min(home_pet_data:get_const(power_upper_limit), Vigor+ AddVigor),
                            NewRole = NRole2#role{m_home_pet = MPet#m_home_pet{vigor = NVigor}},
                            erase(home_pet_dialogue),
                            do_dialogue_notice(Vigor, AddVigor),
                            {ok, NewRole, NVigor, DayTalk, DayFeed};
                        {false, #gain{msg = Msg}} ->
                            {false, Msg};
                        {false, #loss{msg = Msg}} ->
                            {false, Msg}
                    end;
                _ ->
                    {false, ?T("没有需要支付的道具")}
            end;
        _ ->
            {false, ?T("没有需要支付的道具")}
    end.

do_dialogue_notice(Vigor, AddVigor) when AddVigor > 0 ->
    MaxAddVigor = home_pet_data:get_const(power_upper_limit),
    RelAdd = min(AddVigor, max(0, MaxAddVigor - Vigor - AddVigor)),
    case RelAdd > 0 of
        true -> notice:alert(util:fbin(?T("精力值+~w"), [RelAdd]));
        _ -> notice:alert(util:fbin(?T("宠物精力已满 精力值+~w"), [RelAdd]))
    end;
do_dialogue_notice(_Vigor, _AddVigor) ->
    ok.

get_dialogue_count(#role{m_home_pet = #m_home_pet{day_feed = Count}}, 2) -> Count;
get_dialogue_count(#role{m_home_pet = #m_home_pet{day_talk = Count}}, _) -> Count.
get_limit_dialogue_count(2) -> home_pet_data:get_const(pocket_money_upper_limit);
get_limit_dialogue_count(_) -> home_pet_data:get_const(conversation_upper_limit).
del_count(Role = #role{m_home_pet = MPet = #m_home_pet{day_feed = Count}}, 2) -> Role#role{m_home_pet = MPet#m_home_pet{day_feed = Count + 1}};
del_count(Role = #role{m_home_pet = MPet = #m_home_pet{day_talk = Count}}, _) -> Role#role{m_home_pet = MPet#m_home_pet{day_talk = Count + 1}}.

%% @doc 设置萌宠名字
-spec set_name(#role{}, binary()) -> ok.
set_name(_Role = #role{m_home_pet = #m_home_pet{name = Name}}, Name) -> {false, ?T("名字没有任何变化")};
set_name(_Role, <<"【"/utf8, _Bin/binary>>) -> {false, ?T("名字不合法")};
set_name(Role = #role{m_home_pet = #m_home_pet{rename_count = Count}}, Name) ->
    case home_pet:check_name(Name) of
        {ok, Name1}->
            Loss = format:val_to_loss(get_rename_expend(Count), home_pet_set_name),
            case role_gain:do(Role, Loss) of
                {ok, NRole = #role{m_home_pet = MHomePet}} ->
                    log:log_gain(Loss, Role, NRole, ?log_home_pet_rename, <<>>),
                    NCount = Count + 1,
                    NewMHomePet = MHomePet#m_home_pet{name = Name1, rename_count = NCount},
                    {ok, NRole#role{m_home_pet = NewMHomePet}, Name1, NCount};
                {false, #loss{msg = Msg}} ->
                    {false, Msg}
            end;
        {false, Msg} ->
            {false, Msg}
    end.
%%get_rename_expend(0) -> [];
get_rename_expend(_) -> [{3, home_pet_data:get_const(rename_cost)}].

%% @doc 激活明信片
-spec add_photos(#role{}, pos_integer()) -> #role{}.
add_photos(Role = #role{m_home_pet = MPet = #m_home_pet{photos_next_id = Id, photos = Photos, photos_had = PhotosHad}}, BId) ->
    NMPet = MPet#m_home_pet{photos_next_id = Id + 1, photos = [{Id, BId} |Photos], photos_had = [BId | lists:delete(BId, PhotosHad)]},
    sys_conn:pack_send(26112, {?item_type_pet_card, [{Id, BId}]}),
    Role#role{m_home_pet = NMPet}.

%% @doc 激活日记
-spec add_diarys(#role{}, pos_integer()) -> #role{}.
add_diarys(Role = #role{m_home_pet = MPet = #m_home_pet{diarys_next_id = Id, diarys = Diarys}}, BId) ->
    NMPet = MPet#m_home_pet{diarys_next_id = Id + 1, diarys = [{Id, BId} |Diarys]},
    sys_conn:pack_send(26112, {?item_type_pet_diary, [{Id, BId}]}),
    Role#role{m_home_pet = NMPet}.

%% @doc 推送精力值
-spec push_vigor(#role{}) -> ok.
push_vigor(#role{m_home_pet = #m_home_pet{vigor = Vigor, vigor_time = VigorTime}}) ->
    sys_conn:pack_send(26101, {Vigor, VigorTime}).

%% @doc 推送宠物事件
-spec push_evt(#role{}) -> ok.
push_evt(#role{m_home_pet = #m_home_pet{acc_evts = AccEvts}}) ->
    sys_conn:pack_send(26105, {AccEvts}).

%% @doc 推送宠物事件
-spec push_all_evt(#role{}) -> ok.
push_all_evt(#role{m_home_pet = #m_home_pet{state = ?home_pet_state_out, city = City, start_time = StartTime, evt_list = Lists}}) ->
    sys_conn:pack_send(26109, {StartTime, Lists, City});
push_all_evt(_Role) ->
    sys_conn:pack_send(26109, {0, [], 0}).

%% @doc 已激活的图鉴
-spec push_all_acc_items(#role{}) -> ok.
push_all_acc_items(#role{m_home_pet = #m_home_pet{acc_items = AccItems}}) ->
    sys_conn:pack_send(26110, {AccItems}).

%% @doc 请求相册/日记
-spec push_all_photos(#role{}, pos_integer()) -> ok.
push_all_photos(#role{m_home_pet = #m_home_pet{photos = Photos}}, ?item_type_pet_card) ->
    sys_conn:pack_send(26111, {?item_type_pet_card, Photos});
push_all_photos(#role{m_home_pet = #m_home_pet{diarys = Photos}}, ?item_type_pet_diary) ->
    sys_conn:pack_send(26111, {?item_type_pet_diary, Photos});
push_all_photos(_Role, Type) ->
    sys_conn:pack_send(26111, {Type, []}).

%% @doc 请求相册/日记
-spec del_all_photos(#role{}, pos_integer(), pos_integer()) -> ok.
del_all_photos(Role = #role{m_home_pet = MPet = #m_home_pet{photos = Photos}}, ?item_type_pet_card, Id) ->
    NRole = Role#role{m_home_pet = MPet#m_home_pet{photos = lists:keydelete(Id, 1, Photos)}},
    {ok, NRole};
del_all_photos(Role = #role{m_home_pet = MPet = #m_home_pet{diarys = Photos}}, ?item_type_pet_diary, Id) ->
    NRole = Role#role{m_home_pet = MPet#m_home_pet{diarys = lists:keydelete(Id, 1, Photos)}},
    {ok, NRole};
del_all_photos(Role, _Type, _Id) ->
    {ok, Role}.
