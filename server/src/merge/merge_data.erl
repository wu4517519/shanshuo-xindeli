%%----------------------------------------------------
%% @doc 合服模块基础数据
%%
%% @author yqhuang(QQ:19123767)
%% @end
%%----------------------------------------------------
-module(merge_data).

-export([
        tables/0
        ,tables/1
    ]
).

-include("common.hrl").
-include("merge.hrl").
-include("guild.hrl").
-include("mail.hrl").
-include("friend.hrl").
-include("profile.hrl").
-include("partner.hrl").
-include("adventure.hrl").
-include("var.hrl").
-include("arena.hrl").
-include("recruit.hrl").
-include("market_gold.hrl").
-include("market_silver.hrl").
-include("shipping.hrl").
-include("endless.hrl").
-include("escort.hrl").
-include("guild_dun.hrl").
-include("guild_war.hrl").
-include("sky_ladder.hrl").
-include("invite_code.hrl").
-include("drop.hrl").
-include("role_room.hrl").
-include("arena_elite.hrl").
-include("home.hrl").
-include("primus.hrl").
-include("guild_secret_area.hrl").
-include("guild_marketplace.hrl").
-include("arena_cluster.hrl").
-include("expedition.hrl").
-include("holiday_term_begins.hrl").
-include("monopoly_dungeons.hrl").
-include("weekly.hrl").
-include("holiday_petard.hrl").
-include("holiday_lucky_dog.hrl").

tables() ->
    MergeType = merge_util:get_merge_type(),
    tables(MergeType).
tables(center) ->
    {ok, [
        ]};
tables(_MergeType) ->
    List = [
        #merge_table{table = <<"role">>, name = <<"角色基础信息表">>, dao = merge_dao_role, delete_expire = role}
        ,#merge_table{table = <<"role_ext">>, name = <<"角色信息表">>, dao = merge_dao_mergeall}
        ,#merge_table{table = <<"role_assets">>, name = <<"角色资产信息表">>, dao = merge_dao_mergeall, delete_expire = role}
        ,#merge_table{table = <<"mod_charge">>, name = <<"充值表">>, dao = merge_dao_mergeall_outcols, columns = ["id"]}
        ,#merge_table{table = <<"mod_old_name">>, name = <<"曾用名">>, dao = merge_dao_mergeall}
        ,#merge_table{table = <<"mod_notice">>, name = <<"系统公告">>, dao = merge_dao_mergefirst}
        ,#merge_table{table = <<"mod_holiday_son">>, name = <<"后台子活动">>, dao = merge_dao_mergefirst}
        ,#merge_table{table = <<"mod_holiday_total">>, name = <<"后台总活动">>, dao = merge_dao_mergefirst}
        ,#merge_table{table = <<"mod_self_charge">>, name = <<"自充值账号">>, dao = merge_dao_mergefirst}
        ,#merge_table{table = <<"mod_keywords">>, name = <<"关键词">>, dao = merge_dao_mergefirst}
        ,#merge_table{table = <<"mod_keyword_ad">>, name = <<"关键词">>, dao = merge_dao_mergefirst}
        ,#merge_table{table = <<"role_auth_adult">>, name = <<"防沉迷设置">>, dao = merge_dao_mergefirst}
        ,#merge_table{table = <<"mod_vip_exclusive">>, name = <<"VIP专属礼包">>, dao = merge_dao_mergefirst}

         %% dets
        ,#merge_table{table = <<"env">>, name = <<"环境变量">>, dao = merge_dets_env}
        %% 联盟数据
        ,#merge_table{table = <<"guild.dets">>, name = <<"联盟数据">>, dao = merge_dets_guild}
        ,#merge_table{table = <<"guild_merge.dets">>, name = <<"联盟合并数据">>, dao = merge_dets, columns = [guild_merge, "guild_merge.dets", set, #g_merge.gid, undefined]}
        ,#merge_table{table = <<"guild_mem_red_packet.dets">>, name = <<"联盟红包合并数据">>, dao = merge_dets, columns = [guild_mem_red_packet, "guild_mem_red_packet.dets", set, #g_mem_red_packet.id, undefined]}
        %% 个人变量
        ,#merge_table{table = <<"role_misc_ext.dets">>, name = <<"个人额外数据">>, dao = merge_dets, columns = [role_misc_ext, "role_misc_ext.dets", set, 1, undefined]}
        ,#merge_table{table = <<"role_other_var.dets">>, name = <<"个人全局变量数据">>, dao = merge_dets, columns = [role_other_var, "role_other_var.dets", set, #role_var.id, undefined]}
        ,#merge_table{table = <<"role_day_var.dets">>, name = <<"个人天变量数据">>, dao = merge_dets, columns = [role_day_var, "role_day_var.dets", set, #role_var.id, undefined]}
        ,#merge_table{table = <<"role_timeout_var.dets">>, name = <<"个人自动超时变量数据">>, dao = merge_dets, columns = [role_timeout_var, "role_timeout_var.dets", set, #role_var.id, undefined]}
        %% 邮件 好友
        ,#merge_table{table = <<"mailbox.dets">>, name = <<"邮件数据">>, dao = merge_dets, columns = [mailbox, "mailbox.dets", duplicate_bag, #mail.to, undefined]}
        ,#merge_table{table = <<"role_friend.dets">>, name = <<"好友角色信息数据">>, dao = merge_dets, columns = [role_friend, "role_friend.dets", set, #role_friend.id, undefined]}
        ,#merge_table{table = <<"role_friend_cross.dets">>, name = <<"跨服好友角色信息数据">>, dao = merge_dets, columns = [role_friend_cross, "role_friend_cross.dets", set, #role_friend.id, undefined]}
        ,#merge_table{table = <<"friends.dets">>, name = <<"好友关系数据">>, dao = merge_dets, columns = [friends, "friends.dets", duplicate_bag, #friend.myid, undefined]}
        ,#merge_table{table = <<"sns_black_list.dets">>, name = <<"黑名单数据">>, dao = merge_dets, columns = [sns_black_list, "sns_black_list.dets", duplicate_bag, 1, undefined]}
        %% 邀请码
        ,#merge_table{table = <<"invite_code_role.dets">>, name = <<"邀请码角色信息数据">>, dao = merge_dets, columns = [invite_code_role, "invite_code_role.dets", set, #invite_code_role.role_id, undefined]}
        ,#merge_table{table = <<"invite_code_bind.dets">>, name = <<"邀请码角色绑定信息数据">>, dao = merge_dets, columns = [invite_code_bind, "invite_code_bind.dets", set, #invite_code_bind.role_id, undefined]}
        ,#merge_table{table = <<"invite_code_return_bind.dets">>, name = <<"邀请码角色绑定信息数据">>, dao = merge_dets, columns = [invite_code_return_bind, "invite_code_return_bind.dets", set, #invite_code_bind.role_id, undefined]}
        %% 掉落
        ,#merge_table{table = <<"drop_bag.dets">>, name = <<"掉落信息数据">>, dao = merge_dets, columns = [drop_bag, "drop_bag.dets", set, #drop_bag.id, undefined]}
        %% 排行榜
         ,#merge_table{table = <<"sys_rank.dets">>, name = <<"排行榜">>, dao = merge_dets_rank}
        %% 竞技场数据合并
        %% ,#merge_table{table = <<"arena_role.dets">>, name = <<"竞技角色数据">>, dao = merge_dets, columns = [arena_role, "arena_role.dets", set, #arena_role.id, undefined]}
        %% %% 召唤数据合并
        %% ,#merge_table{table = <<"recruit_limit.dets">>, name = <<"召唤数据">>, dao = merge_dets, columns = [recruit_limit, "recruit_limit.dets", set, #recruit_limit.key, undefined]}
        %% %% 市场数据合并
        %% ,#merge_table{table = <<"market_gold_item.dets">>, name = <<"金币市场数据">>, dao = merge_dets_first, columns = [market_gold_item_tab, "market_gold_item.dets", set, #market_gold_item.base_id, undefined]}
        %% ,#merge_table{table = <<"market_silver_shop.dets">>, name = <<"银币市场摊位数据">>, dao = merge_dets, columns = [market_silver_shop_tab, "market_silver_shop.dets", set, #market_silver_shop.rid, undefined]}
        %% ,#merge_table{table = <<"market_silver_price.dets">>, name = <<"银币市场数据">>, dao = merge_dets_first, columns = [market_silver_price_tab, "market_silver_price.dets", set, #market_silver_price.item_base_id, undefined]}
        %% 无尽雇佣合并
        ,#merge_table{table = <<"endless_employ.dets">>, name = <<"无尽雇佣数据">>, dao = merge_dets, columns = [endless_employ, "endless_employ.dets", set, #endless_employ.rid, undefined]}
        ,#merge_table{table = <<"endless_employ_point.dets">>, name = <<"无尽雇佣数据">>, dao = merge_dets, columns = [endless_employ_point, "endless_employ_point.dets", set, 1, undefined]}
        ,#merge_table{table = <<"expedition_employ.dets">>, name = <<"远征雇佣数据">>, dao = merge_dets, columns = [expedition_employ, "expedition_employ.dets", set, #expedition_employ.rid, undefined]}
        %% %% 萌兽夺宝合并
        %% ,#merge_table{table = <<"escort_data.dets">>, name = <<"萌兽夺宝数据">>, dao = merge_dets, columns = [escort_data, "escort_data.dets", set, #escort.id, undefined]}
        %% %% 联盟副本合并
        %% ,#merge_table{table = <<"guild_dun.dets">>, name = <<"联盟副本数据">>, dao = merge_dets, columns = [guild_dun, "guild_dun.dets", set, #guild_dun.id, undefined]}
        %% %% 联盟战合并
        %% ,#merge_table{table = <<"guild_war_sign.dets">>, name = <<"联盟战数据">>, dao = merge_dets, columns = [guild_war_sign, "guild_war_sign.dets", set, #guild_war_sign.gid, undefined]}
        %% ,#merge_table{table = <<"guild_war_guild_match.dets">>, name = <<"联盟战数据">>, dao = merge_dets, columns = [guild_war_guild_match, "guild_war_guild_match.dets", set, 1, undefined]}
        %% 联盟副本合并
        ,#merge_table{table = <<"guild_dun.dets">>, name = <<"联盟副本数据">>, dao = merge_dets, columns = [guild_dun, "guild_dun.dets", set, #guild_dun.id, undefined]}
        ,#merge_table{table = <<"guild_dun_rank_role.dets">>, name = <<"联盟副本boss伤害数据">>, dao = merge_dets, columns = [guild_dun_rank_boss, "guild_dun_rank_role.dets", set, #guild_dun_rank_boss.boss_id, undefined]}
        %%公会秘境合并
        ,#merge_table{table = <<"guild_secret_area.dets">>, name = <<"公会秘境数据">>, dao = merge_dets, columns = [guild_secret_area, "guild_secret_area.dets", set, #guild_secret_area.id, undefined]}
        ,#merge_table{table = <<"guild_secret_area_rank.dets">>, name = <<"公会秘境数据">>, dao = merge_dets, columns = [guild_secret_area_rank, "guild_secret_area_rank.dets", set, #guild_secret_area_rank.id, undefined]}
        %%公会宝库合并
        ,#merge_table{table = <<"guild_marketplace.dets">>, name = <<"公会宝库数据">>, dao = merge_dets, columns = [guild_marketplace, "guild_marketplace.dets", set, #guild_marketplace.id, undefined]}
        %% 个人空间相关数据合并
        ,#merge_table{table = <<"room_fans_num.dets">>, name = <<"粉丝数量数据">>, dao = merge_dets, columns = [room_fans_num, "room_fans_num.dets", set, #room_fans_num.id, undefined]}
        ,#merge_table{table = <<"role_room_1.dets">>, name = <<"粉丝关系数据">>, dao = merge_dets, columns = [c_room_fans_1, "role_room_1.dets", duplicate_bag, #room_fans.myid, undefined]}
        ,#merge_table{table = <<"role_room_2.dets">>, name = <<"粉丝关系数据">>, dao = merge_dets, columns = [c_room_fans_2, "role_room_2.dets", duplicate_bag, #room_fans.myid, undefined]}
        ,#merge_table{table = <<"role_room_3.dets">>, name = <<"粉丝关系数据">>, dao = merge_dets, columns = [c_room_fans_3, "role_room_3.dets", duplicate_bag, #room_fans.myid, undefined]}
        ,#merge_table{table = <<"role_room_4.dets">>, name = <<"粉丝关系数据">>, dao = merge_dets, columns = [c_room_fans_4, "role_room_4.dets", duplicate_bag, #room_fans.myid, undefined]}
        ,#merge_table{table = <<"role_room_5.dets">>, name = <<"粉丝关系数据">>, dao = merge_dets, columns = [c_room_fans_5, "role_room_5.dets", duplicate_bag, #room_fans.myid, undefined]}
        %% 留言板数据合并
        ,#merge_table{table = <<"room_bbs_message.dets">>, name = <<"留言板数据">>, dao = merge_dets, columns = [room_bbs_message, "room_bbs_message.dets", duplicate_bag, #room_bbs_message.id, undefined]}
        ,#merge_table{table = <<"room_bbs_message_below.dets">>, name = <<"留言板灯泡数据">>, dao = merge_dets, columns = [room_bbs_message_below, "room_bbs_message_below.dets", duplicate_bag, #room_bbs_message_below.id, undefined]}
        %% 离线成就数据合并
        ,#merge_table{table = <<"room_feat_info.dets">>, name = <<"离线成就数据">>, dao = merge_dets, columns = [room_feat_info, "room_feat_info.dets", set, 1, undefined]}
        %% 精英赛相关
        ,#merge_table{table = <<"arena_elite_role.dets">>, name = <<"精英赛角色数据">>, dao = merge_dets, columns = [arena_elite_role, "arena_elite_role.dets", set, #c_e_role.id, undefined]}
        ,#merge_table{table = <<"arena_elite_mirror.dets">>, name = <<"精英赛镜像数据">>, dao = merge_dets, columns = [arena_elite_mirror, "arena_elite_mirror.dets", set, #arena_elite_role.id, undefined]}
        ,#merge_table{table = <<"arena_elite_reward_lev.dets">>, name = <<"精英赛结算时玩家段位数据">>, dao = merge_dets, columns = [arena_elite_reward_lev, "arena_elite_reward_lev.dets", set, 1, undefined]}
        ,#merge_table{table = <<"arena_elite_other.dets">>, name = <<"精英赛额外数据">>, dao = merge_dets_arena_elite, columns = [arena_elite_other, "arena_elite_other.dets", set, 1, undefined]}
        ,#merge_table{table = <<"arena_elite_hallows_award.dets">>, name = <<"精英赛排名头像框数据处理">>, dao = merge_dets, columns = [arena_elite_hallows_award, "arena_elite_hallows_award.dets", set, 1, undefined]}
        %% 家园相关
        ,#merge_table{table = <<"home_1.dets">>, name = <<"家园数据">>, dao = merge_dets, columns = [home_1, "home_1.dets", set, #home.id, undefined]}
        ,#merge_table{table = <<"home_2.dets">>, name = <<"家园数据">>, dao = merge_dets, columns = [home_2, "home_2.dets", set, #home.id, undefined]}
        ,#merge_table{table = <<"home_3.dets">>, name = <<"家园数据">>, dao = merge_dets, columns = [home_3, "home_3.dets", set, #home.id, undefined]}
        ,#merge_table{table = <<"home_4.dets">>, name = <<"家园数据">>, dao = merge_dets, columns = [home_4, "home_4.dets", set, #home.id, undefined]}
        ,#merge_table{table = <<"home_5.dets">>, name = <<"家园数据">>, dao = merge_dets, columns = [home_5, "home_5.dets", set, #home.id, undefined]}
        ,#merge_table{table = <<"home_rand_visit_bak.dets">>, name = <<"家园数据访问角色">>, dao = merge_dets, columns = [home_rand_visit_bak, "home_rand_visit_bak.dets", set, #home_rand_visit.id, undefined]}
        %% 星河神殿
        ,#merge_table{table = <<"primus.dets">>, name = <<"星河神殿">>, dao = merge_dets, columns = [primus, "primus.dets", set, #primus.pos, fun primus_mgr:merge_convert/1]}
        %% 剧情副本
        ,#merge_table{table = <<"dungeon_info.dets">>, name = <<"剧情副本">>, dao = merge_dets, columns = [dungeon_info, "dungeon_info.dets", set, 1, undefined]}
        %% 活动
        ,#merge_table{table = <<"holiday_merge_holiday.dets">>, name = <<"活动">>, dao = merge_dets, columns = [holiday_merge_holiday, "holiday_merge_holiday.dets", set, 1, undefined]}
        %% 跨服竞技场
        ,#merge_table{table = <<"arena_cluster_role.dets">>, name = <<"跨服竞技机器人">>, dao = merge_dets, columns = [arena_cluster_role, "arena_cluster_role.dets", set, #arena_cluster_role.id, undefined]}
        ,#merge_table{table = <<"arena_cluster_role_bak.dets">>, name = <<"跨服竞技机器人">>, dao = merge_dets, columns = [arena_cluster_role_bak, "arena_cluster_role_bak.dets", set, #arena_cluster_role.id, undefined]}
        %% 召唤相关
        ,#merge_table{table = <<"recruit_limit.dets">>, name = <<"普通召唤">>, dao = merge_dets, columns = [recruit_limit, "recruit_limit.dets", set, #recruit_limit.key, undefined]}
        ,#merge_table{table = <<"recruit_limit_holiday.dets">>, name = <<"活动召唤">>, dao = merge_dets, columns = [recruit_limit_holiday, "recruit_limit_holiday.dets", set, #recruit_limit.key, undefined]}
        ,#merge_table{table = <<"holy_eqm_lottery_limit.dets">>, name = <<"神装召唤">>, dao = merge_dets, columns = [holy_eqm_lottery_limit, "holy_eqm_lottery_limit.dets", set, #recruit_limit.key, undefined]}
        ,#merge_table{table = <<"holiday_sprite_limit_lottery.dets">>, name = <<"精灵召唤">>, dao = merge_dets, columns = [holiday_sprite_limit_lottery, "holiday_sprite_limit_lottery.dets", set, #recruit_limit.key, undefined]}
        %% 开学季相关
        ,#merge_table{table = <<"holiday_term_begins_boss.dets">>, name = <<"开学季BOSS">>, dao = merge_dets, columns = [holiday_term_begins_boss, "holiday_term_begins_boss.dets", set, #holiday_term_begins_boss.id, undefined]}
        ,#merge_table{table = <<"term_begins_role.dets">>, name = <<"开学季BOSS">>, dao = merge_dets, columns = [term_begins_role, "term_begins_role.dets", set, #holiday_term_begins_boss_rank_role.r_id, undefined]}
        ,#merge_table{table = <<"term_begins_paper.dets">>, name = <<"开学季BOSS">>, dao = merge_dets, columns = [term_begins_paper, "term_begins_paper.dets", set, 1, undefined]}
        %% 组队竞技场
%%        ,#merge_table{table = <<"arena_team_count.dets">>, name = <<"组队竞技场">>, dao = merge_dets, columns = [arena_team_count, "arena_team_count.dets", set, 1, undefined]}
%%        ,#merge_table{table = <<"arena_role_team.dets">>, name = <<"组队竞技场">>, dao = merge_dets, columns = [arena_role_team, "arena_role_team.dets", set, 1, undefined]}
        %%圣夜奇境boss
        ,#merge_table{table = <<"monopoly_dungeons.dets">>, name = <<"圣夜奇境boss">>, dao = merge_dets, columns = [monopoly_dungeons, "monopoly_dungeons.dets", set, #monopoly_dungeons.id, undefined]}
        %% 圣夜奇境boss公会排行榜
        ,#merge_table{table = <<"monopoly_dungeons_guild_rank.dets">>, name = <<"圣夜奇境boss公会排行榜">>, dao = merge_dets, columns = [monopoly_dungeons_guild_rank, "monopoly_dungeons_guild_rank.dets", set, #monopoly_dungeons_guild_rank.id, fun monopoly_dungeons_guild_rank:merge_convert/1]}
        %% 周报数据
        ,#merge_table{table = <<"role_weekly_report.dets">>, name = <<"周报数据">>, dao = merge_dets, columns = [role_weekly_report, "role_weekly_report.dets", set, #role_weekly_report.rid, undefined]}
        %% 新版回归活动
        ,#merge_table{table = <<"holiday_return_new_red_packet.dets">>, name = <<"回归红包数据">>, dao = merge_dets_first, columns = [holiday_return_new_red_packet, "holiday_return_new_red_packet.dets", set, #petard_red_packet.id, undefined]}
        ,#merge_table{table = <<"holiday_return_new_exchage_item.dets">>, name = <<"获得兑换道具数量">>, dao = merge_dets, columns = [holiday_return_new_exchage_item, "holiday_return_new_exchage_item.dets", set, 1, undefined]}
        %% 嘉年华活动数据
        ,#merge_table{table = <<"role_carnival_share.dets">>, name = <<"嘉年华数据">>, dao = merge_dets, columns = [role_carnival_share, "role_carnival_share.dets", set, 1, undefined]}
        %% 新春锦鲤活动
        ,#merge_table{table = <<"holiday_lucky_dog_info.dets">>, name = <<"新春锦鲤数据">>, dao = merge_dets_first, columns = [holiday_lucky_dog_info, "holiday_lucky_dog_info.dets", set, #holiday_lucky_dog_info.camp_id, undefined]}
        %% 客服反馈数据
        ,#merge_table{table = <<"feedback_log.dets">>, name = <<"客服反馈数据">>, dao = merge_dets, columns = [feedback_log, "feedback_log.dets", duplicate_bag, #role_feedback_info.role_id, undefined]}
        ,#merge_table{table = <<"feedback_do_submit.dets">>, name = <<"客服反馈待上传数据">>, dao = merge_dets, columns = [feedback_do_submit, "feedback_do_submit.dets", set, 1, undefined]}
    ],
    {ok, List}.

