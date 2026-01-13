-- tao database
drop database if exists social_network_pro;
create database social_network_pro;
use social_network_pro;

-- bang users
create table users (
    user_id int auto_increment primary key,
    username varchar(50) not null unique,
    password varchar(255) not null,
    email varchar(100) not null unique,
    created_at datetime default current_timestamp
);

-- bang posts
create table posts (
    post_id int auto_increment primary key,
    user_id int,
    content text not null,
    created_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id)
);

-- bang comments
create table comments (
    comment_id int auto_increment primary key,
    post_id int,
    user_id int,
    content text not null,
    created_at datetime default current_timestamp,
    foreign key (post_id) references posts(post_id),
    foreign key (user_id) references users(user_id)
);

-- bang friends
create table friends (
    user_id int,
    friend_id int,
    status varchar(20),
    foreign key (user_id) references users(user_id),
    foreign key (friend_id) references users(user_id),
    check (status in ('pending','accepted'))
);

-- bang likes
create table likes (
    user_id int,
    post_id int,
    foreign key (user_id) references users(user_id),
    foreign key (post_id) references posts(post_id),
    unique (user_id, post_id)
);

-- bai 1: them va hien thi users
insert into users (username, password, email)
values 
('thanh','123456','admin@gmail.com'),
('an','123456','an@gmail.com'),
('binh','123456','binh@gmail.com');

select * from users;

-- bai 2: view thong tin cong khai
create view vw_public_users as
select user_id, username, created_at
from users;

select * from vw_public_users;
select user_id, username, created_at from users;

-- loi ich: an mat khau, email → bao mat du lieu

-- bai 3: index tim kiem user
create index idx_users_username
on users(username);

select * from users
where username like '%an%';

-- bai 4: procedure tao bai viet
delimiter $$

create procedure sp_create_post (
    in p_user_id int,
    in p_content text
)
begin
    if exists (select 1 from users where user_id = p_user_id) then
        insert into posts(user_id, content)
        values (p_user_id, p_content);
    else
        signal sqlstate '45000'
        set message_text = 'user khong ton tai';
    end if;
end$$

delimiter ;

call sp_create_post(1, 'bai viet dau tien');
call sp_create_post(2, 'hoc mysql rat vui');

-- bai 5: view news feed 7 ngay
create view vw_recent_posts as
select *  
from posts
where created_at >= now() - interval 7 day;

select * from vw_recent_posts
order by created_at desc;

-- bai 6: index toi uu bai viet
create index idx_posts_user
on posts(user_id);

create index idx_posts_user_created
on posts(user_id, created_at);

select *
from posts
where user_id = 1
order by created_at desc;

-- composite index giup loc + sap xep nhanh hon

-- bai 7: thong ke so bai viet
delimiter $$

create procedure sp_count_posts (
    in p_user_id int,
    out p_total int
)
begin
    select count(*) into p_total
    from posts
    where user_id = p_user_id;
end$$

delimiter ;

call sp_count_posts(1, @total);
select @total as tong_bai_viet;

-- bai 8: view with check option
create view vw_active_users as
select *
from users
where username is not null
with check option;

-- insert/update sai dieu kien se bi tu choi

-- bai 9: ket ban
delimiter $$

create procedure sp_add_friend (
    in p_user_id int,
    in p_friend_id int
)
begin
    if p_user_id = p_friend_id then
        signal sqlstate '45000'
        set message_text = 'khong the ket ban voi chinh minh';
    else
        insert into friends(user_id, friend_id, status)
        values (p_user_id, p_friend_id, 'pending');
    end if;
end$$

delimiter ;

call sp_add_friend(1,2);

-- bai 10: goi y ban be
delimiter $$

create procedure sp_suggest_friends (
    in p_user_id int,
    inout p_limit int
)
begin
    declare counter int default 0;

    while counter < p_limit do
        select user_id, username
        from users
        where user_id <> p_user_id
        limit counter, 1;
        set counter = counter + 1;
    end while;
end$$

delimiter ;

set @limit = 2;
call sp_suggest_friends(1, @limit);

-- bai 11: thong ke top post
create index idx_likes_post
on likes(post_id);

create view vw_top_posts as
select 
    p.post_id,
    p.content,
    count(l.user_id) as total_likes
from posts p
left join likes l on p.post_id = l.post_id
group by p.post_id
order by total_likes desc
limit 5;

select * from vw_top_posts;

-- bai 12: quan ly binh luan
delimiter $$

create procedure sp_add_comment (
    in p_user_id int,
    in p_post_id int,
    in p_content text
)
begin
    if not exists (select 1 from users where user_id = p_user_id) then
        signal sqlstate '45000'
        set message_text = 'user khong ton tai';
    elseif not exists (select 1 from posts where post_id = p_post_id) then
        signal sqlstate '45000'
        set message_text = 'post khong ton tai';
    else
        insert into comments(user_id, post_id, content)
        values (p_user_id, p_post_id, p_content);
    end if;
end$$

delimiter ;

call sp_add_comment(1,1,'binh luan dau tien');

create view vw_post_comments as
select 
    c.content,
    u.username,
    c.created_at
from comments c
join users u on c.user_id = u.user_id;

select * from vw_post_comments;

-- bai 13: quan ly like
delimiter $$

create procedure sp_like_post (
    in p_user_id int,
    in p_post_id int
)
begin
    if exists (
        select 1 from likes 
        where user_id = p_user_id and post_id = p_post_id
    ) then
        signal sqlstate '45000'
        set message_text = 'da like roi';
    else
        insert into likes(user_id, post_id)
        values (p_user_id, p_post_id);
    end if;
end$$

delimiter ;

call sp_like_post(1,1);

create view vw_post_likes as
select post_id, count(*) as total_likes
from likes
group by post_id;

select * from vw_post_likes;

-- bai 14: tim kiem user va bai viet
delimiter $$

create procedure sp_search_social (
    in p_option int,
    in p_keyword varchar(100)
)
begin
    if p_option = 1 then
        select * from users
        where username like concat('%', p_keyword, '%');
    elseif p_option = 2 then
        select * from posts
        where content like concat('%', p_keyword, '%');
    else
        signal sqlstate '45000'
        set message_text = 'lua chon khong hop le';
    end if;
end$$

delimiter ;

call sp_search_social(1, 'an');
call sp_search_social(2, 'mysql');
